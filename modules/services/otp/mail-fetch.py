# Print "subject\nplain text" of the newest unread INBOX message, or nothing.
#
# Usage: otp-mail-fetch CONFIG ALIAS
#   CONFIG - goimapnotify JSON config; the account is looked up by "alias".
#
# - The mailbox is opened read-only (EXAMINE) and the body is fetched with
#   BODY.PEEK, so the message is never marked as read.
# - Only a message younger than MAX_AGE seconds and with a UID newer than the
#   last one handled (kept in $STATE_DIRECTORY) is printed. This keeps old
#   unread mail and IDLE events for other changes from re-sending codes.
# - Nothing about the message is ever written to stderr (journald).
import email
import email.policy
import imaplib
import json
import os
import sys
import time
from html.parser import HTMLParser

MAX_AGE = 600
MAX_CHARS = 20000


class HTMLText(HTMLParser):
    SKIP = {"script", "style", "head", "title"}
    BLOCK = {"p", "div", "br", "tr", "td", "li", "h1", "h2", "h3", "h4", "table"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts = []
        self.skip = 0

    def handle_starttag(self, tag, attrs):
        if tag in self.SKIP:
            self.skip += 1
        elif tag in self.BLOCK:
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if tag in self.SKIP and self.skip:
            self.skip -= 1
        elif tag in self.BLOCK:
            self.parts.append("\n")

    def handle_data(self, data):
        if not self.skip:
            self.parts.append(data)


def html_to_text(html):
    parser = HTMLText()
    parser.feed(html)
    parser.close()
    return "".join(parser.parts)


def message_text(msg):
    subject = str(msg.get("Subject", ""))
    part = msg.get_body(preferencelist=("plain", "html"))
    body = ""
    if part is not None:
        try:
            body = part.get_content()
        except (LookupError, ValueError):
            payload = part.get_payload(decode=True) or b""
            body = payload.decode("utf-8", "replace")
        if part.get_content_subtype() == "html":
            body = html_to_text(body)
    return (subject + "\n" + body)[:MAX_CHARS]


def log(alias, reason):
    print(f"otp-mail-fetch[{alias}]: {reason}", file=sys.stderr)


def read_state(path):
    try:
        with open(path) as f:
            validity, uid = f.read().split(":")
            return validity, int(uid)
    except (OSError, ValueError):
        return None, 0


def write_state(path, validity, uid):
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(f"{validity}:{uid}")
    os.replace(tmp, path)


def fetch(account, state_path):
    alias = account["alias"]
    with imaplib.IMAP4_SSL(account["host"], account["port"], timeout=30) as imap:
        imap.login(account["username"], account["password"])
        imap.select("INBOX", readonly=True)
        validity = imap.response("UIDVALIDITY")[1][0].decode()

        _, data = imap.uid("SEARCH", None, "UNSEEN")
        uids = [int(x) for x in data[0].split()]
        if not uids:
            log(alias, "no unseen messages")
            return None
        uid = max(uids)

        last_validity, last_uid = read_state(state_path)
        if last_validity == validity and uid <= last_uid:
            log(alias, f"uid {uid} already handled")
            return None
        write_state(state_path, validity, uid)

        _, data = imap.uid("FETCH", str(uid), "(INTERNALDATE BODY.PEEK[])")
        item = next((x for x in data if isinstance(x, tuple)), None)
        if item is None:
            log(alias, f"uid {uid} not fetched")
            return None
        received = imaplib.Internaldate2tuple(item[0])
        if received is None or time.time() - time.mktime(received) > MAX_AGE:
            log(alias, f"uid {uid} older than {MAX_AGE}s, skipped")
            return None

        msg = email.message_from_bytes(item[1], policy=email.policy.default)
        log(alias, f"uid {uid} fetched")
        return message_text(msg)


def main():
    config_path, alias = sys.argv[1], sys.argv[2]
    with open(config_path) as f:
        accounts = json.load(f)["configurations"]
    account = next(a for a in accounts if a.get("alias") == alias)
    state_dir = os.environ.get("STATE_DIRECTORY", ".")
    try:
        text = fetch(account, os.path.join(state_dir, f"{alias}.uid"))
    except imaplib.IMAP4.error as e:
        print(f"otp-mail-fetch[{alias}]: IMAP error: {str(e)[:200]}", file=sys.stderr)
        sys.exit(1)
    except Exception as e:
        print(f"otp-mail-fetch[{alias}]: {type(e).__name__}", file=sys.stderr)
        sys.exit(1)
    if text:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()

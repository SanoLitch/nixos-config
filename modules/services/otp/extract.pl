#!/usr/bin/env perl
# Reads a message (SMS / e-mail text) on stdin and prints the most likely
# one-time code, or nothing. Never prints anything else: the caller runs as a
# systemd service and message text must not end up in the journal.
#
# Rules:
#   - a keyword (код, code, OTP, пароль, password, verification, ...) must be present;
#   - candidates: 4-8 digits, "123 456"/"123-456", or upper-case alphanumeric
#     codes with at least one letter and one digit ("AB12-CD34", "X7K9QP");
#   - amounts, dates, times, phone/card/order numbers are rejected by context;
#   - the candidate closest to a keyword wins (digits beat alphanumerics).
use strict;
use warnings;
use utf8;
use Encode qw(decode);

binmode STDOUT, ':encoding(UTF-8)';

my $raw = do { local $/; <STDIN> } // '';
my $text = decode('UTF-8', $raw);    # invalid bytes -> U+FFFD, silently
$text = substr($text, 0, 20000);
$text =~ s/[\x{00A0}\x{2007}\x{202F}]/ /g;
$text =~ s/\s+/ /g;

my $kw_re = qr/\b(?:код\w*|code|codes|otp|парол\w*|password|passcode|pin|verification|verify|подтвержд\w*|одноразов\w*)\b/i;
my $not_kw_before = qr/(?:promo|промо|скидк\w*|discount|coupon|купон\w*)\W*$/i;

my @kw;
while ($text =~ /$kw_re/g) {
    my ($s, $e) = ($-[0], $+[0]);
    next if substr($text, 0, $s) =~ $not_kw_before;
    push @kw, [$s, $e];
}
exit 0 unless @kw;

# Context that disqualifies a number when it directly precedes it.
my $bad_before = qr/(?:заказ\w*|order|счет\w*|счёт\w*|номер\w*|№|#|карт\w*|card|ending|оканч\w*|сумм\w*|amount|баланс\w*|balance|тел\w*|phone|инн|договор\w*|ticket|билет\w*|рейс\w*|flight|[*\$€₽])\W*$/i;
my $bad_after  = qr/^\s*(?:₽|руб\w*|р\.|р\b|rub\b|usd\b|eur\b|\$|€|%|шт\b|г\.|г\b|год\w*|km\b|км\b|kg\b|кг\b|мин\w*|min\b|сек\w*|sec\b)/i;

my @cand;    # [code, start, end, penalty]
sub add_candidates {
    my ($re, $penalty, $filter) = @_;
    while ($text =~ /$re/g) {
        my ($s, $e, $code) = ($-[0], $+[0], $&);
        next if $filter && !$filter->($code);
        my $before = substr($text, $s > 24 ? $s - 24 : 0, $s > 24 ? 24 : $s);
        next if $before =~ $bad_before;
        next if substr($text, $e, 12) =~ $bad_after;
        $code =~ s/[ -]//g if $penalty == 5;    # grouped digits -> plain digits
        push @cand, [$code, $s, $e, $penalty];
    }
}

# Plain digits. Not glued to letters/digits, not part of a date/time/decimal.
add_candidates(qr/(?<![\w+])(?<!\d[.,:\/-])\d{4,8}(?!\w)(?![.,:\/-]\d)/, 0);
# Grouped digits: "123 456", "123-456".
add_candidates(qr/(?<![\w+.,:\/-])\d{3}[ -]\d{3}(?!\w)(?![ .,:\/-]\d)/, 5);
# Alphanumeric: upper case, at least one letter and one digit.
add_candidates(
    qr/(?<![\w-])(?:[A-Z0-9]{2,8}(?:-[A-Z0-9]{2,8}){1,3}|[A-Z0-9]{5,10})(?![\w-])/,
    15,
    sub { $_[0] =~ /[A-Z]/ && $_[0] =~ /\d/ },
);

my ($best, $best_score);
for my $c (@cand) {
    my ($code, $s, $e, $penalty) = @$c;
    my $limit = $penalty >= 15 ? 40 : 80;
    for my $k (@kw) {
        my ($ks, $ke) = @$k;
        my $dist = $ke <= $s ? $s - $ke : $ks >= $e ? $ks - $e + 3 : 0;   # code after keyword is preferred
        next if $dist > $limit;
        my $score = $dist + $penalty;
        if (!defined $best_score || $score < $best_score) {
            ($best, $best_score) = ($code, $score);
        }
    }
}

print "$best\n" if defined $best;

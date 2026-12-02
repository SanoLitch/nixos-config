{ lib, ... }:
{
  plugins = {
    lint.enable = true;
    lsp-signature.enable = true;
    lsp-lines.enable = true;

    lsp = {
      enable = true;
      inlayHints = true;

      servers = {
        vtsls.enable = true;
        vue_ls.enable = true;
        tailwindcss.enable = true;
        jsonls.enable = true;
        html.enable = true;
        eslint.enable = true;
        cssls.enable = true;
        taplo.enable = true;
        dprint.enable = true;
      };
      keymaps = {
        lspBuf = {
          # gd = {
          #   action = "definition";
          #   desc = "Goto Definition";
          # };
          # gr = {
          #   action = "references";
          #   desc = "Goto References";
          # };
          # gD = {
          #   action = "declaration";
          #   desc = "Goto Declaration";
          # };
          # gI = {
          #   action = "implementation";
          #   desc = "Goto Implementation";
          # };
          # gT = {
          #   action = "type_definition";
          #   desc = "Type Definition";
          # };
          K = {
            action = "hover";
            desc = "Hover";
          };
          "<leader>cr" = {
            action = "rename";
            desc = "Rename";
          };
          "<leader>ca" = {
            action = "code_action";
            desc = "Code Action";
          };
          "<C-k>" = {
            action = "signature_help";
            desc = "Signature Help";
          };
        };

        diagnostic = {
          "<leader>cd" = {
            action = "open_float";
            desc = "Line Diagnostics";
          };
          "]d" = {
            action = "goto_next";
            desc = "Next Diagnostic";
          };
          "[d" = {
            action = "goto_prev";
            desc = "Previous Diagnostic";
          };
        };
      };
    };
  };

  extraConfigLua = ''
    for _, lhs in ipairs({ "grt", "gri", "grr", "gra", "grn" }) do
      pcall(vim.keymap.del, "n", lhs)
    end
  '';
}

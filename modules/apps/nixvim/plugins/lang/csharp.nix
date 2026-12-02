{ pkgs, ... }:
{
  plugins = {
    # Roslyn LSP for C#, Unity, and Godot (.NET/Mono)
    roslyn = {
      enable = true;
      settings = {
        broad_search = true;
        lock_target = true;
        silent = true;
      };
    };

    # .NET project management (build, run, test, restore, nuget)
    easy-dotnet = {
      enable = true;
      settings = {
        auto_bootstrap_namespace = true;
        picker = "telescope";
      };
    };

    # Godot GDScript LSP (connects to Godot editor on 127.0.0.1:6005)
    lsp.servers.gdscript = {
      enable = true;
      package = null;
    };

    # Debugging for C# / .NET / Godot
    dap = {
      adapters.coreclr = {
        __raw = ''
          {
            type = "executable",
            command = "${pkgs.netcoredbg}/bin/netcoredbg",
            args = { "--interpreter=vscode" },
          }
        '';
      };
      configurations.cs = [
        {
          type = "coreclr";
          request = "launch";
          name = "Launch .NET (netcoredbg)";
          program.__raw = ''
            function()
              return vim.fn.input("Path to dll: ", vim.fn.getcwd() .. "/bin/Debug/", "file")
            end
          '';
        }
        {
          type = "coreclr";
          request = "attach";
          name = "Attach to .NET / Godot Process";
          processId.__raw = "require('dap.utils').pick_process";
        }
      ];
    };
  };

  filetype.extension = {
    # Unity
    asmdef = "json";
    asmref = "json";
    uxml = "xml";
    uss = "css";
    shader = "hlsl";
    cginc = "hlsl";
    compute = "hlsl";
    # MSBuild / .NET
    csproj = "xml";
    props = "xml";
    targets = "xml";
    # Godot
    gdshader = "gdshader";
    gdshaderinc = "gdshader";
    tscn = "gdresource";
    tres = "gdresource";
  };

  extraConfigLua = ''
    vim.lsp.config("roslyn", {
      settings = {
        ["csharp|inlay_hints"] = {
          csharp_enable_inlay_hints_for_implicit_object_creation = true,
          csharp_enable_inlay_hints_for_implicit_variable_types = true,
          csharp_enable_inlay_hints_for_lambda_parameter_types = true,
          csharp_enable_inlay_hints_for_types = true,
          dotnet_enable_inlay_hints_for_indexer_parameters = true,
          dotnet_enable_inlay_hints_for_literal_parameters = true,
          dotnet_enable_inlay_hints_for_object_creation_parameters = true,
          dotnet_enable_inlay_hints_for_other_parameters = true,
          dotnet_enable_inlay_hints_for_parameters = true,
        },
        ["csharp|code_lens"] = {
          dotnet_enable_references_code_lens = true,
        },
      },
    })
  '';

  extraPackages = with pkgs; [
    dotnet-sdk
    netcoredbg
  ];
}

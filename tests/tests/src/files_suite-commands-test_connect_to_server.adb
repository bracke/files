with Ada.Directories;
with Files_Suite.Listings;
with Files.Controller.Testing;
with Files.Known_Servers;
with Files.Model.Network;
with Files.Prompts;
with Files.Types;
separate (Files_Suite.Commands)
   procedure Test_Connect_To_Server (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      use type Files.Commands.Command_Id;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Ctrl     : constant Guikit.Input.Modifier_Set := [Guikit.Input.Control_Key => True, others => False];
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Result   : Files.Controller.Controller_Result;
      Known    : Files.Types.String_Vectors.Vector;
   begin
      Assert (Files.Prompts.Server_Address ("smb://nas/media") = "smb://nas/media", "a URL is taken as typed");
      Assert (Files.Prompts.Server_Address (" SFTP://me@host/srv ") = "sftp://me@host/srv",
              "the scheme is lower case, the spaces around gone");
      Assert (Files.Prompts.Server_Address ("ssh://host") = "sftp://host", "ssh is sftp");
      Assert (Files.Prompts.Server_Address ("\\nas\media\photos") = "smb://nas/media/photos",
              "a Windows share is smb");
      Assert (Files.Prompts.Server_Address ("//nas/media") = "smb://nas/media", "so is //server/share");
      Assert (Files.Prompts.Server_Address ("nas/media") = "smb://nas/media", "a bare server/share is smb");
      Assert (Files.Prompts.Server_Address ("/home/me") = "", "a local path is no server");
      Assert (Files.Prompts.Server_Address ("C:\Users") = "", "nor is a Windows path");
      Assert (Files.Prompts.Server_Address ("file:///tmp") = "", "nor a file URL");
      Assert (Files.Prompts.Server_Address ("my nas/share") = "", "a server's name has no space");
      Assert (Files.Prompts.Server_Address ("") = "", "nothing is nothing");

      Assert (Files.Prompts.Without_Password ("ftp://me:p@ss@nas/a:b@c") = "ftp://me@nas/a:b@c",
              "a password is left out, the user kept");
      Assert (Files.Prompts.Without_Password ("smb://nas:445/x") = "smb://nas:445/x", "a port is no password");
      Assert (Files.Prompts.Without_Password ("ftp://me:pa/ss@nas/x") = "ftp://me@nas/x",
              "a password holding a / is left out whole");
      Assert (Files.Prompts.Without_Password ("ftp://me@corp:pa/ss@nas/x") = "ftp://me@corp@nas/x",
              "so is one after a user holding an @");
      Assert (Files.Prompts.Without_Password ("smb://nas:445/me@home") = "smb://nas:445/me@home"
              and then Files.Prompts.Without_Password ("sftp://[fe80::a]/me@home") = "sftp://[fe80::a]/me@home",
              "an @ in a folder's name follows no password");

      Reset_Root;
      Ada.Directories.Create_Path (Join (Root, "share"));
      declare
         Settings_Path : constant String := Join (Root, "settings.conf");
      begin
         Assert (Files.Known_Servers.Load (Settings_Path).Is_Empty, "no server is known at first");
         Files.Known_Servers.Remember (Settings_Path, "smb://a/x");
         Files.Known_Servers.Remember (Settings_Path, "smb://b/y");
         Files.Known_Servers.Remember (Settings_Path, "smb://a/x");
         Known := Files.Known_Servers.Load (Settings_Path);
         Assert (Natural (Known.Length) = 2 and then Ada.Strings.Unbounded.To_String (Known (1)) = "smb://a/x",
                 "the server used last comes first, once");
         Files.Known_Servers.Remember (Settings_Path, "ftp://me:secret@nas/x");
         Assert (Ada.Strings.Unbounded.To_String (Files.Known_Servers.Load (Settings_Path) (1)) = "ftp://me@nas/x",
                 "a password is not kept");
         for Index in 1 .. 12 loop
            Files.Known_Servers.Remember (Settings_Path, "smb://s" & Integer'Image (Index));
         end loop;
         Assert (Natural (Files.Known_Servers.Load (Settings_Path).Length) = Files.Known_Servers.Kept,
                 "at most ten are kept");
      end;

      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_K, Ctrl);
      Assert (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Connect_Server,
              "Ctrl+K asks for an address");
      Assert (Files.Model.Network.Known_Servers_Stale (Model), "and has the known servers read");
      Known.Clear;
      Known.Append (Ada.Strings.Unbounded.To_Unbounded_String ("smb://nas/media"));
      Known.Append (Ada.Strings.Unbounded.To_Unbounded_String ("sftp://other/srv"));
      Files.Controller.Show_Known_Servers (Model, Known);
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Assert (Files.Model.Command_Palette.Result_Count (Model) = 2, "nothing typed lists the known servers");
      Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "nas"));
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Assert (Files.Model.Command_Palette.Result_Count (Model) = 2,
              "what was typed, then the known servers that hold it");
      Files.Model.Command_Palette.Set_Query (Model, "nas/photos");
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Assert (Files.Model.Command_Palette.Result_Count (Model) = 1, "a known server without it is left out");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return);
      Assert (Result.Command = Files.Commands.Connect_To_Server_Command, "Enter connects");
      Assert (not Files.Model.Command_Palette.Is_Open (Model), "the prompt closes");
      Assert (Files.Model.Network.Connection_Wanted (Model) = "smb://nas/photos", "to the address typed");
      Assert (Files.Model.Launch_Is_Noted (Model), "and the bottom bar says it is being opened");

      Files.Model.Network.Set_Connection (Model, "smb://elsewhere", True, Join (Root, "share"), "");
      Assert (Files.Model.Network.Reached_Folder (Model) = "", "an answer for another address is dropped");
      Files.Model.Network.Set_Connection (Model, "smb://nas/photos", True, Join (Root, "share"), "");
      Assert (Files.Model.Network.Reached_Address (Model) = "smb://nas/photos", "reached, it waits to be opened");
      Files.Controller.Open_Reached_Server (Model, Settings);
      Files_Suite.Support.Assert_Equal (Files.Model.Current_Path (Model), Join (Root, "share"),
                                        "the folder it was reached at is the view");
      Assert (Files.Model.Network.Reached_Folder (Model) = "", "and nothing waits any more");

      Files.Model.Network.Request_Connection (Model, "sftp://down");
      Files.Model.Network.Set_Connection (Model, "sftp://down", False, "", "no route");
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "error.connect_server",
                                        "a server not reached is said on the error line");
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Path (Model), "sftp://down (no route)",
                                        "with what the host said");

      Files.Model.Network.Request_Connection (Model, "ftp://me:s cret@nas/x");
      Files.Model.Network.Set_Connection
        (Model, "ftp://me:s cret@nas/x", False, "",
         "gio: ftp://me:s cret@nas/x: refused, 'ftp://me:s%20cret@nas/x' too");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Last_Error_Path (Model),
         "ftp://me@nas/x (gio: ftp://me@nas/x: refused, 'ftp://me@nas/x' too)",
         "the password is left out of what the host said too");
   end Test_Connect_To_Server;

separate (Check_All)
   procedure Check_Executable_CLI_Help is

      --  The version alire.toml declares: its `version = "..."` line, so
      --  the check follows a release's version bump instead of naming one.
      function Manifest_Version return String is
         File : Ada.Text_IO.File_Type;
         Key  : constant String := "version = """;
      begin
         Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Root & "/alire.toml");
         while not Ada.Text_IO.End_Of_File (File) loop
            declare
               Line : constant String := Ada.Text_IO.Get_Line (File);
            begin
               if Line'Length > Key'Length + 1
                 and then Line (Line'First .. Line'First + Key'Length - 1) = Key
                 and then Line (Line'Last) = '"'
               then
                  Ada.Text_IO.Close (File);
                  return Line (Line'First + Key'Length .. Line'Last - 1);
               end if;
            end;
         end loop;
         Ada.Text_IO.Close (File);
         raise Program_Error with "alire.toml declares no version";
      end Manifest_Version;

   begin
      Run_And_Require_Output
        (Label   => "files long help",
         Dir             => Root,
         Program         => "./bin/files",
         Args            => [1 => new String'("--help")],
         Output_Path     => Temp_Path ("help-long.txt"),
         Required_First  => "Usage: files",
         Required_Second => "--settings PATH");
      Run_And_Require_Output
        (Label   => "files short help",
         Dir             => Root,
         Program         => "./bin/files",
         Args            => [1 => new String'("-h")],
         Output_Path     => Temp_Path ("help-short.txt"),
         Required_First  => "Usage: files",
         Required_Second => "--help, -h");
      Run_And_Require_Output
        (Label   => "files version",
         Dir             => Root,
         Program         => "./bin/files",
         Args            => [1 => new String'("--version")],
         Output_Path     => Temp_Path ("version.txt"),
         Required_First  => "files ",
         Required_Second => Manifest_Version);
   end Check_Executable_CLI_Help;

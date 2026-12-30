with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Project_Tools.Files;
with Project_Tools.Packaging;
with Sibling_Pins;

--  Files' installers, built from the staged tree its archive is made
--  from (bin/files, share/, README.md, the licences, INSTALL.md):
--
--    package_installers linux   STAGED VERSION OUT
--    package_installers macos   STAGED VERSION OUT PLATFORM
--    package_installers windows STAGED VERSION OUT PLATFORM
--
--  writing files-VERSION-linux-x86_64.deb and .rpm, the .dmg, or
--  files-VERSION-PLATFORM-setup.exe to OUT. Run it from the repository
--  root: it reads alire.toml and packaging/. The mechanics are
--  Project_Tools.Packaging's; what is here is what Files' packages
--  say about it. The Linux packages begin with a list of the sibling
--  projects CI builds at an old revision (Sibling_Pins), which stops
--  nothing: one may be held back, and CI has no branch to compare with.
procedure Package_Installers is

   use Ada.Strings.Unbounded;

   package Packaging renames Project_Tools.Packaging;

   function "+" (Item : String) return Unbounded_String renames To_Unbounded_String;

   procedure Usage is
   begin
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "usage: package_installers linux STAGED VERSION OUT" & ASCII.LF
         & "       package_installers macos|windows STAGED VERSION OUT PLATFORM");
      Ada.Command_Line.Set_Exit_Status (2);
   end Usage;

   function Argument (Number : Positive) return String is (Ada.Command_Line.Argument (Number));

begin
   if Ada.Command_Line.Argument_Count < 4 then
      Usage;
      return;
   end if;

   declare
      Manifest : constant String := Project_Tools.Files.Read_Raw_File ("alire.toml");
      App      : constant Packaging.Application :=
        (Program      => +"files",
         Display_Name => +"Files",
         Identifier   => +"dk.bracke.files",
         Summary      => +"Desktop file manager",
         Description  =>
           +("Files is a desktop file manager for browsing, searching, organising" & ASCII.LF
             & "and opening local files. It is written in Ada and draws with Vulkan."),
         Maintainer   => +Packaging.Manifest_Value (Manifest, "maintainers"),
         Homepage     => +Packaging.Manifest_Value (Manifest, "website"),
         License      => +Packaging.Manifest_Value (Manifest, "licenses"),
         Deb_Section  => +"utils",
         Mac_Category => +"public.app-category.productivity",
         Mac_Icon     => +"packaging/macos/files.icns");
      Format  : constant String := Argument (1);
      Staged  : constant String := Argument (2);
      Version : constant String := Argument (3);
      Output  : constant String := Argument (4);
   begin
      if Format = "linux" and then Ada.Command_Line.Argument_Count = 4 then
         declare
            Siblings : constant Sibling_Pins.Outcome := Sibling_Pins.Report (".");
         begin
            if Siblings.Outdated > 0 then
               Ada.Text_IO.Put_Line ("package_installers: packaging all the same");
            end if;
         end;
         --  Besides /opt/files, where the desktop looks for them: the menu
         --  entry, the icon and the AppStream metadata, all from share/.
         Packaging.Build_Linux_Packages
           (App, Staged, Version, Output,
            Extras         =>
              [(Source      => +(Staged & "/share/applications/files.desktop"),
                Destination => +"/usr/share/applications/files.desktop"),
               (Source      => +(Staged & "/share/icons/hicolor/scalable/apps/files.svg"),
                Destination => +"/usr/share/icons/hicolor/scalable/apps/files.svg"),
               (Source      => +(Staged & "/share/metainfo/dk.bracke.files.metainfo.xml"),
                Destination => +"/usr/share/metainfo/dk.bracke.files.metainfo.xml")],
            --  A font to draw with and colour emoji, which Files looks for
            --  but does not need.
            Deb_Recommends => [+"fonts-dejavu-core | fonts-noto-core", +"fonts-noto-color-emoji"],
            Rpm_Recommends => [1 => +"google-noto-color-emoji-fonts"]);
      elsif Format = "macos" and then Ada.Command_Line.Argument_Count = 5 then
         Packaging.Build_Mac_Disk_Image (App, Staged, Version, Output, Platform => Argument (5));
      elsif Format = "windows" and then Ada.Command_Line.Argument_Count = 5 then
         Packaging.Build_Windows_Installer
           (Script      => "packaging/windows/files.iss",
            Staged      => Staged,
            Version     => Version,
            Output_Dir  => Output,
            Output_Name => "files-" & Version & "-" & Argument (5) & "-setup");
      else
         Usage;
      end if;
   end;
exception
   when Error : Packaging.Packaging_Error =>
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error, "package_installers: " & Ada.Exceptions.Exception_Message (Error));
      Ada.Command_Line.Set_Exit_Status (1);
end Package_Installers;

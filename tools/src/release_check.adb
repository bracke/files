with Ada.Command_Line;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Files_Icons;
with Imagelib;
with Project_Tools.Alire_Manifests;
with Project_Tools.Files;
with Project_Tools.Release_Checks;
with Project_Tools.Text;
with Tool_Paths;

--  Release-readiness checker for the files crate. Validates, using the shared
--  project_tools release helpers, that the project can be published: the
--  pin-free release manifest is publishable and in sync with the pinned
--  development manifest, the required release artifacts exist, and the release
--  notes are a maintained changelog. Run via tools/bin/release_check.
procedure Release_Check is
   use Ada.Text_IO;
   use Ada.Strings.Unbounded;

   function Project_Root return String renames Tool_Paths.Project_Root;

   --  Extract the value of the manifest's top-level version = "..." field.
   function Manifest_Version (Path : String) return String is
      Content : constant String := To_String (Project_Tools.Text.Read_Text_File (Path));
      Marker  : constant String := "version = """;
      First   : constant Natural := Ada.Strings.Fixed.Index (Content, Marker);
   begin
      if First = 0 then
         return "";
      end if;

      declare
         Start : constant Positive := First + Marker'Length;
         Stop  : constant Natural := Ada.Strings.Fixed.Index (Content (Start .. Content'Last), """");
      begin
         if Stop = 0 then
            return "";
         end if;

         return Content (Start .. Stop - 1);
      end;
   end Manifest_Version;

   Root         : constant String := Project_Root;
   Checker      : constant Project_Tools.Release_Checks.Checker :=
     Project_Tools.Release_Checks.Create (Root);
   Dev_Manifest : constant String := Root & "/alire.toml";
   Rel_Manifest : constant String := Root & "/alire.release.toml";

   procedure Require_Text (Path : String; Text : String) is
   begin
      Project_Tools.Files.Require_Contains
        (Path,
         Text,
         "missing required text in " & Path & ": " & Text,
         Quiet => False);
   end Require_Text;

   procedure Require_Alire_GNAT_15 is
   begin
      Require_Text (Root & "/alire.toml", "gnat_native = ""=15.2.1""");
      Require_Text (Root & "/alire.release.toml", "gnat_native = ""=15.2.1""");
      Require_Text (Root & "/tests/alire.toml", "gnat_native = ""=15.2.1""");
      Require_Text (Root & "/tools/alire.toml", "gnat_native = ""=15.2.1""");
      Require_Text (Root & "/alire/alire.lock", "gnat=15.2.1");
      Require_Text (Root & "/alire/alire.lock", "version = ""15.2.1""");
      Require_Text (Root & "/tools/alire/alire.lock", "gnat=15.2.1");
      Require_Text (Root & "/tools/alire/alire.lock", "version = ""15.2.1""");
   end Require_Alire_GNAT_15;

   package Declaration_Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);

   --  Compare declarations in the flat tables used by these two manifests.
   --  This includes version constraints and build actions, not just crate names.
   function Declarations (Path : String; Table : String) return Declaration_Sets.Set is
      File   : File_Type;
      Result : Declaration_Sets.Set;
      Active : Boolean := False;
      Ordinal : Natural := 0;
   begin
      Open (File, In_File, Path, Form => "shared=no");
      while not End_Of_File (File) loop
         declare
            Line : constant String := Ada.Strings.Fixed.Trim (Get_Line (File), Ada.Strings.Both);
         begin
            if Line'Length > 0 and then Line (Line'First) = '[' then
               --  A conditional table ([[actions.'case(os)'.windows]]) is the
               --  same table: its header is kept with its entries.
               Active := Line = "[[" & Table & "]]"
                 or else Ada.Strings.Fixed.Index (Line, "[[" & Table & ".") = Line'First;
               if Active and then Line /= "[[" & Table & "]]" then
                  Ordinal := Ordinal + 1;
                  Result.Include (Natural'Image (Ordinal) & ":" & Line);
               end if;
            elsif Active and then Line'Length > 0 and then Line (Line'First) /= '#' then
               Ordinal := Ordinal + 1;
               Result.Include ((if Table = "actions" then Natural'Image (Ordinal) & ":" else "") & Line);
            end if;
         end;
      end loop;
      Close (File);
      return Result;
   end Declarations;

   procedure Require_Manifest_Parity is
      use type Declaration_Sets.Set;
      Tables : constant Project_Tools.Alire_Manifests.String_List :=
        [To_Unbounded_String ("depends-on"), To_Unbounded_String ("actions")];
   begin
      for Table of Tables loop
         if Declarations (Dev_Manifest, To_String (Table)) /= Declarations (Rel_Manifest, To_String (Table)) then
            Project_Tools.Release_Checks.Fail
              ("development and release manifests differ in " & To_String (Table));
         end if;
      end loop;
   end Require_Manifest_Parity;
begin
   if not Project_Tools.Files.File_Exists (Root & "/files.gpr") then
      Put_Line
        (Standard_Error,
         "release_check must be run from the files project root or tools directory");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   --  Required release artifacts.
   Project_Tools.Release_Checks.Require_File (Checker, "alire.toml");
   Project_Tools.Release_Checks.Require_File (Checker, "alire.release.toml");
   Project_Tools.Release_Checks.Require_File (Checker, "README.md");
   Project_Tools.Release_Checks.Require_File (Checker, "share/doc/files/release-notes.md");
   --  The load-only i18n serves formatting from data files at runtime, so a
   --  release must bundle the three data sets files reads (tools/i18n_bundle,
   --  run post-build): formats, units and normalization.
   Project_Tools.Release_Checks.Require_File
     (Checker, "share/i18n/formats.i18ndata");
   Project_Tools.Release_Checks.Require_File
     (Checker, "share/i18n/units/en.i18ndata");
   Project_Tools.Release_Checks.Require_File
     (Checker, "share/i18n/normalization.i18ndata");
   --  PDF thumbnails draw standard-font text with pdflib's URW fonts, bundled
   --  by the same tool, with their licence notice.
   Project_Tools.Release_Checks.Require_File (Checker, "share/pdf-fonts/NimbusSans-Regular.otf");
   Project_Tools.Release_Checks.Require_File (Checker, "share/pdf-fonts/COPYRIGHT.debian");
   Require_Alire_GNAT_15;
   Require_Manifest_Parity;

   --  The icons the packages ship must be what the drawing gives: an edit to
   --  the SVG without tools/bin/make_icons would ship the old picture on
   --  Windows and macOS only.
   Project_Tools.Release_Checks.Require_File (Checker, Files_Icons.Drawing);
   declare
      use type Imagelib.Byte_Array;
   begin
      if Files_Icons.Read (Root & "/" & Files_Icons.Windows_File) /= Files_Icons.Windows_Icon (Root) then
         Project_Tools.Release_Checks.Fail
           (Files_Icons.Windows_File & " is not what " & Files_Icons.Drawing & " gives; run tools/bin/make_icons");
      end if;
      if Files_Icons.Read (Root & "/" & Files_Icons.Mac_File) /= Files_Icons.Mac_Icon (Root) then
         Project_Tools.Release_Checks.Fail
           (Files_Icons.Mac_File & " is not what " & Files_Icons.Drawing & " gives; run tools/bin/make_icons");
      end if;
   end;

   --  The release manifest must be publishable: pin-free, named "files" and
   --  declaring a license; and every crate files depends on that the
   --  development manifest pins to a sibling checkout is a release dependency
   --  there, through a published version constraint (read from the pins, so a
   --  new sibling is covered the day it is pinned). A pin of a crate files
   --  does not depend on -- a dependency's own sibling (imagelib's jpeglib
   --  and giflib), pinned here only because Alire takes pins from the root --
   --  arrives in a release through that dependency, not through files.
   Project_Tools.Alire_Manifests.Require_Pin_Free_Crate_Manifest (Rel_Manifest, "files");
   Project_Tools.Alire_Manifests.Require_No_Local_Pins (Rel_Manifest);
   declare
      Dependencies : constant Declaration_Sets.Set := Declarations (Dev_Manifest, "depends-on");

      --  Whether the development manifest declares a dependency on Name.
      function Depends_On (Name : String) return Boolean is
      begin
         for Dependency of Dependencies loop
            declare
               Equals : constant Natural := Ada.Strings.Fixed.Index (Dependency, "=");
            begin
               if Equals > Dependency'First
                 and then Ada.Strings.Fixed.Trim (Dependency (Dependency'First .. Equals - 1), Ada.Strings.Both)
                   = Name
               then
                  return True;
               end if;
            end;
         end loop;
         return False;
      end Depends_On;
   begin
      for Pin of Declarations (Dev_Manifest, "pins") loop
         declare
            Equals : constant Natural := Ada.Strings.Fixed.Index (Pin, "=");
         begin
            if Equals > Pin'First then
               declare
                  Name : constant String := Ada.Strings.Fixed.Trim (Pin (Pin'First .. Equals - 1), Ada.Strings.Both);
               begin
                  if Depends_On (Name) then
                     Require_Text (Rel_Manifest, Name & " = ");
                  end if;
               end;
            end if;
         end;
      end loop;
   end;
   Project_Tools.Release_Checks.Require_Text (Checker, "alire.release.toml", "licenses =");

   --  The development manifest must keep every local runtime workspace pin,
   --  so local builds resolve the sibling checkouts rather than a published
   --  release: a pin lost here fails here, not as a stale crate later.
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "hostkit", "../hostkit");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "humanize", "../humanize");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "i18n", "../i18n");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "messages", "../messages");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "textrender", "../textrender");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "zlib", "../zlib");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "cryptolib", "../cryptolib");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "guikit", "../guikit");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "shaping", "../shaping");
   Project_Tools.Alire_Manifests.Require_Workspace_Pin (Dev_Manifest, "a11y", "../a11ykit");

   --  The two manifests must declare the same version.
   declare
      Dev_Version : constant String := Manifest_Version (Dev_Manifest);
      Rel_Version : constant String := Manifest_Version (Rel_Manifest);
   begin
      if Dev_Version = "" then
         Project_Tools.Release_Checks.Fail ("alire.toml is missing a version");
      elsif Dev_Version /= Rel_Version then
         Project_Tools.Release_Checks.Fail
           ("alire.release.toml version (" & Rel_Version
            & ") must match alire.toml version (" & Dev_Version & ")");
      end if;
   end;

   --  Release notes must be a maintained changelog with an Unreleased section.
   Project_Tools.Release_Checks.Require_Text
     (Checker, "share/doc/files/release-notes.md", "## [Unreleased]");

   Put_Line ("files release checks passed");
exception
   when Program_Error =>
      --  The project_tools Require_*/Fail helpers print a diagnostic and set
      --  the failure exit status before raising; swallow the propagated raise
      --  so the tool exits with that status and no Ada traceback.
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   when Unexpected : others =>
      --  Anything else (a manifest that cannot be opened, say) is no finding
      --  of a check: say what it was, since nothing else has.
      Put_Line (Standard_Error, "release_check failed: " & Ada.Exceptions.Exception_Information (Unexpected));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Release_Check;

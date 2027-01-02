with Ada.Command_Line;
with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Containers.Indefinite_Hashed_Sets;
with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with GNAT.OS_Lib;

with Project_Tools.Ada_Source;
with Project_Tools.Ada_Source.Tokens;
with Project_Tools.AUnit_Checks;
with Project_Tools.Files;
with Project_Tools.Processes;
with Project_Tools.Source_Budgets;
with Project_Tools.Text;
with Project_Tools.Tree_Checks;
with Check_Support;
with Name_Resolution;
with Token_Structure;
use Project_Tools.Ada_Source;
use Project_Tools.Text;
use Name_Resolution;
use Token_Structure;
use Check_Support;

--  Each check is a subunit of its own, check_all-<check>.adb (the largest
--  split further, check_all-<check>-<part>.adb); this body keeps what several
--  checks share, each helper ahead of the first check that uses it, and runs
--  the checks in order.
procedure Check_All is
   use Ada.Strings.Unbounded;
   use Ada.Text_IO;
   --  Ada source as tokens, for the checks that must not be fooled by a
   --  comment or a string literal that spells what they look for, nor by
   --  how a statement is laid out over lines.
   package Tokens renames Project_Tools.Ada_Source.Tokens;

   --  The helpers every check shares (Report, the Require_* guards, the
   --  sources of src/ and the suite) are Check_Support's. Check_Support's
   --  homograph of a use-visible Project_Tools guard is declared again
   --  here, so this declaration hides that one in every check.
   procedure Require_Only_Allowed_With_Clauses
     (Source_Path : String;
      Prefix      : String;
      Allowed     : String_List;
      Quiet       : Boolean := False) is
   begin
      Check_Support.Require_Only_Allowed_With_Clauses (Source_Path, Prefix, Allowed, Quiet);
   end Require_Only_Allowed_With_Clauses;

   procedure Check_CLDR_Importer is separate;

   procedure Check_Line_Lengths_In_File (Path : String) is separate;

   procedure Check_Consecutive_Empty_Lines_In_File (Path : String) is separate;

   function Is_Whitespace_Checked_File (Name : String) return Boolean is
   begin
      return Name = ".gitignore"
        or else Ends_With (Name, ".yml")
        or else Ends_With (Name, ".adb")
        or else Ends_With (Name, ".ads")
        or else Ends_With (Name, ".gpr")
        or else Ends_With (Name, ".h")
        or else Ends_With (Name, ".toml")
        or else Ends_With (Name, ".desktop")
        or else Ends_With (Name, ".icon")
        or else Ends_With (Name, ".manifest")
        or else Ends_With (Name, ".xml")
        or else Ends_With (Name, ".svg");
   end Is_Whitespace_Checked_File;

   procedure Check_Whitespace_In_File (Path : String) is separate;

   --  Report each line of Path holding a byte above 127: Alire's TOML reader
   --  takes a manifest to be ASCII.
   procedure Check_Ascii_Only_In_File (Path : String) is separate;

   --  Every text file of the project the line checks read: the text files
   --  (Is_Text_Project_File) of the source, test, tooling, configuration and
   --  share trees, build output skipped, and the manifests, project files and
   --  ignore lists at the roots of the main, test and tooling crates, the
   --  release manifest and the CI workflow.
   function Project_Text_Files return Project_Tools.Files.Path_List is
      use type Project_Tools.Files.Path_List;

      function Text_Files_In (Path : String) return Project_Tools.Files.Path_List is
         Found  : constant Project_Tools.Files.Path_List :=
           Project_Tools.Files.List_Tree (Path, "*", Not_Project_Directories);
         Result : Project_Tools.Files.Path_List (1 .. Found'Length);
         Last   : Natural := 0;
      begin
         for Item of Found loop
            if Is_Text_Project_File (Ada.Directories.Simple_Name (To_String (Item))) then
               Last := Last + 1;
               Result (Last) := Item;
            end if;
         end loop;
         return Result (1 .. Last);
      end Text_Files_In;

      At_Roots : constant Project_Tools.Files.Path_List :=
        --  Files at the root itself, and the CI workflow (a .yml, which
        --  the walk below does not take for a project text file).
        [To_Unbounded_String (Root & "/.gitignore"),
         To_Unbounded_String (Root & "/.github/workflows/ci.yml"),
         To_Unbounded_String (Root & "/alire.release.toml"),
         To_Unbounded_String (Root & "/alire.toml"),
         To_Unbounded_String (Root & "/files.gpr")];

      --  Every top-level folder: a new one is read the day it is added.
      Directories : constant Project_Tools.Files.Path_List := Top_Level_Directories;

      --  Folders that hold no text of the project's own: the agents'
      --  settings and notes, which their tools write.
      function Agent_Folder (Path : String) return Boolean is
        (Ada.Directories.Simple_Name (Path) in ".claude" | ".codex" | ".agents" | ".config");

      function Walk (Index : Positive) return Project_Tools.Files.Path_List is
        (if Index > Directories'Last then At_Roots
         elsif Agent_Folder (To_String (Directories (Index))) then Walk (Index + 1)
         else Text_Files_In (To_String (Directories (Index))) & Walk (Index + 1));
   begin
      return Walk (Directories'First);
   end Project_Text_Files;

   --  One pass over Project_Text_Files running every line check on each:
   --  line length, consecutive empty lines and, where it applies
   --  (Is_Whitespace_Checked_File), tabs and trailing whitespace.
   procedure Check_Project_Text_Files is separate;

   procedure Check_GNATdoc_In_File (Path : String) is separate;
   procedure Check_GNATdoc_Comments is separate;

   --  Every test package is in the suite, and every Test_* routine a suite
   --  body declares is registered there: a declared, stubbed and written
   --  test that nobody registers compiles cleanly and never runs.
   procedure Check_AUnit_Test_Registration is separate;

   function Has_Non_Ada_Tooling_Extension (Name : String) return Boolean is
      Lower_Name : constant String := Ada.Characters.Handling.To_Lower (Name);
   begin
      --  Python artifacts (.py/.pyc/__pycache__) are detected separately by
      --  Project_Tools.Tree_Checks.Check_No_Generated_Python; this scan covers
      --  the remaining non-Ada shell/script tooling extensions.
      return
        Ends_With (Lower_Name, ".sh")
        or else Ends_With (Lower_Name, ".bash")
        or else Ends_With (Lower_Name, ".zsh")
        or else Ends_With (Lower_Name, ".fish")
        or else Ends_With (Lower_Name, ".ps1")
        or else Ends_With (Lower_Name, ".bat")
        or else Ends_With (Lower_Name, ".cmd")
        or else Ends_With (Lower_Name, ".pl")
        or else Ends_With (Lower_Name, ".rb")
        or else Ends_With (Lower_Name, ".awk")
        or else Ends_With (Lower_Name, ".sed")
        or else Ends_With (Lower_Name, ".lua")
        or else Ends_With (Lower_Name, ".php")
        or else Ends_With (Lower_Name, ".js")
        or else Ends_With (Lower_Name, ".ts");
   end Has_Non_Ada_Tooling_Extension;

   function Has_Parser_Generator_Extension (Name : String) return Boolean is
      Lower_Name : constant String := Ada.Characters.Handling.To_Lower (Name);
   begin
      return
        Ends_With (Lower_Name, ".y")
        or else Ends_With (Lower_Name, ".yy")
        or else Ends_With (Lower_Name, ".l")
        or else Ends_With (Lower_Name, ".ll")
        or else Ends_With (Lower_Name, ".g4")
        or else Ends_With (Lower_Name, ".peg");
   end Has_Parser_Generator_Extension;

   function Has_Shebang (Path : String) return Boolean is
      File   : Ada.Text_IO.File_Type;
      Buffer : String (1 .. 2);
      Last   : Natural := 0;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path, Form => "shared=no");
      if not Ada.Text_IO.End_Of_File (File) then
         Ada.Text_IO.Get_Line (File, Buffer, Last);
      end if;
      Ada.Text_IO.Close (File);
      return Last = 2 and then Buffer = "#!";
   exception
      when others =>
         if Ada.Text_IO.Is_Open (File) then
            Ada.Text_IO.Close (File);
         end if;
         return False;
   end Has_Shebang;

   procedure Check_Ada_Only_Tooling_File
     (Name : String;
      Full : String) is separate;

   procedure Check_Ada_Only_Tooling_In_Tree (Path : String) is separate;

   procedure Check_Ada_Only_Tooling_At_Project_Root is separate;

   procedure Check_Ada_Only_Tooling is separate;

   function Looks_Like_User_Text (Literal : String) return Boolean is separate;

   --  The length in tokens of a developer-diagnostic pragma header ("pragma
   --  Compile_Time_Error" and friends) beginning at Toks (From), or 0 when
   --  none does. Their string arguments are compile-time messages for
   --  developers, never localizable user text, so the scanner skips the whole
   --  statement.
   function Diagnostic_Pragma_Length (Toks : Tokens.Token_List; From : Positive) return Natural is
      use Tokens;
   begin
      if From + 1 <= Toks.Last_Index
        and then Is_Word (Toks (From), "pragma")
        and then (Is_Word (Toks (From + 1), "compile_time_error")
                  or else Is_Word (Toks (From + 1), "compile_time_warning")
                  or else Is_Word (Toks (From + 1), "assert"))
      then
         return 2;
      end if;

      return 0;
   end Diagnostic_Pragma_Length;

   --  Call Found for each hard-coded user-visible text Text's code holds:
   --  a string literal, or a run of them joined by "&", that reads as a
   --  phrase (Looks_Like_User_Text). Comments and developer-diagnostic
   --  pragmas hold none.
   procedure Scan_User_Text
     (Text  : String;
      Found : not null access procedure (Line : Positive; Literal : String))
   is separate;

   procedure Check_No_User_Text_Literals (Path : String) is separate;

   --  The user-text scan held to samples of what it must and must not
   --  report, so a scanner that stopped seeing literals cannot pass.
   procedure Check_User_Text_Samples is separate;

   procedure Check_Catalog_Unique_Keys is separate;

   procedure Check_Catalog_Format is separate;

   procedure Check_Catalog_Baseline_Keys is separate;

   --  Every en.error.* key of the catalog is named, as a string literal, by
   --  some source in src/: an error message no code says is dead text.
   procedure Check_Error_Keys_Used is separate;

   package Key_Sets is new Ada.Containers.Indefinite_Hashed_Sets
     (Element_Type        => String,
      Hash                => Ada.Strings.Hash,
      Equivalent_Elements => "=");

   --  The default catalog's text, read once: every key check asks it.
   Catalog_Text   : Unbounded_String;
   Catalog_Loaded : Boolean := False;

   --  The namespaces of the catalog's own keys ("status." of en.status.items):
   --  a literal in one of them names a localization key. Read from the
   --  catalog, so a new namespace is checked the day its first key lands.
   Catalog_Namespaces : Key_Sets.Set;

   --  Keys already reported missing, so the direct, indirect and command
   --  checks, which overlap, report each missing key once.
   Reported_Missing_Keys : Key_Sets.Set;

   procedure Load_Catalog is
      Path : constant String := Root & "/share/files.catalog";
   begin
      if Catalog_Loaded then
         return;
      end if;
      Catalog_Loaded := True;
      if not Project_Tools.Files.File_Exists (Path) then
         return;
      end if;
      Catalog_Text := ASCII.LF & Project_Tools.Text.Read_Text_File (Path);
      declare
         Text  : constant String := To_String (Catalog_Text);
         Start : Natural := Ada.Strings.Fixed.Index (Text, ASCII.LF & "en.");
      begin
         while Start > 0 loop
            declare
               First : constant Positive := Start + 4;
               Dot   : constant Natural := Ada.Strings.Fixed.Index (Text, ".", First);
               Eol   : constant Natural := Ada.Strings.Fixed.Index (Text, [ASCII.LF], First);
            begin
               if Dot > First and then (Eol = 0 or else Dot < Eol) then
                  Catalog_Namespaces.Include (Text (First .. Dot));
               end if;
               Start := Ada.Strings.Fixed.Index (Text, ASCII.LF & "en.", First);
            end;
         end loop;
      end;
   end Load_Catalog;

   function In_Localization_Namespace (Key : String) return Boolean is
      Dot : constant Natural := Ada.Strings.Fixed.Index (Key, ".");
   begin
      Load_Catalog;
      return Dot > Key'First and then Catalog_Namespaces.Contains (Key (Key'First .. Dot));
   end In_Localization_Namespace;

   --  Whether Text begins some catalog key without being one: a prefix the
   --  code completes at run time ("key.name." & Key). Callers ask
   --  only for a literal that '&' follows; a bare literal that is a prefix
   --  is a truncated key, not a fragment.
   function Is_Key_Fragment (Text : String) return Boolean is
   begin
      Load_Catalog;
      return Ada.Strings.Fixed.Index (To_String (Catalog_Text), ASCII.LF & "en." & Text & " = ") = 0
        and then Ada.Strings.Fixed.Index (To_String (Catalog_Text), ASCII.LF & "en." & Text) > 0;
   end Is_Key_Fragment;

   --  Key must be in the default catalog; Where names the source that asks
   --  for it. A key already reported missing is not reported again.
   procedure Require_Catalog_Key (Where : String; Key : String) is
   begin
      Load_Catalog;
      if Ada.Strings.Fixed.Index (To_String (Catalog_Text), ASCII.LF & "en." & Key & " = ") = 0
        and then not Reported_Missing_Keys.Contains (Key)
      then
         Reported_Missing_Keys.Include (Key);
         Report (Where & ": localization key must exist in share/files.catalog: " & Key);
      end if;
   end Require_Catalog_Key;

   procedure Check_Command_Localization_Keys is separate;

   function Is_Complete_Localization_Key (Key : String) return Boolean is
   begin
      return
        Key /= ""
        and then Key /= "settings.conf"
        and then Key (Key'Last) /= '.'
        and then In_Localization_Namespace (Key);
   end Is_Complete_Localization_Key;

   function Is_Indirect_Localization_Key (Key : String) return Boolean is
   begin
      return
        Key /= ""
        and then Key (Key'Last) /= '.'
        and then Key /= "settings.conf"
        and then not Contains (Key, "|")
        and then In_Localization_Namespace (Key);
   end Is_Indirect_Localization_Key;

   procedure Check_Indirect_Localization_Keys_In_File (Path : String) is separate;

   --  How many literal keys Check_Direct_Localization_Call_Keys_In_File
   --  has checked: Check_Localization_Usage holds it to a floor, so a
   --  marker that stopped matching does not pass for keys all present.
   Direct_Localization_Keys : Natural := 0;

   procedure Check_Direct_Localization_Call_Keys_In_File (Path : String) is separate;

   --  Which host this is, is asked of Hostkit.Host.Current: the build's OS
   --  string spelled the same question a second way, and the code around each
   --  spelling drifted (a separator rule here, a path rule there).
   procedure Check_Host_Questions is separate;

   --  A text button is the standard one (Guikit.Widgets.Draw_Button), which
   --  takes no size, padding or colour: Quick Look's were drawn with their own
   --  and looked like no other. It is drawn in one place, Add_Text_Button (and
   --  the compare window's frame), and a source that offers a screen reader a
   --  button any other way is one of those listed, whose buttons are icons,
   --  segments, rows or fields.
   procedure Check_Standard_Buttons is separate;

   --  Thumbnails are made on the refresh tasks and on the UI thread at once,
   --  and images are decoded there and on the Quick Look decoder's task. A
   --  variable at the package level is shared by them, unguarded: one held
   --  the path being written and was overwritten mid-write. State belongs in
   --  the subprogram, or in a protected object.
   procedure Check_Shared_Package_State is separate;

   --  A timer that subtracts from the clock (Clock - Since) overflows when
   --  Since is Time_First, the "never" many timers start from; that raised
   --  on every pass of the event loop and froze every window. Timers in src/
   --  ask Files.Timing.Elapsed, or add (Clock >= Since + Span), instead.
   procedure Check_Clock_Arithmetic is separate;

   --  The environment is read in one place: Files.Environment asks Hostkit,
   --  which knows how each host keeps it (a variable set to "" is no variable
   --  on Windows), so no unit answers differently from the rest.
   procedure Check_Environment_Access is separate;

   --  The by-path file-system units, lower case, one a line: what
   --  Check_Raw_File_System_Calls and Check_Path_Text_Calls read through a
   --  package renaming or instantiation of (Package_Aliases).
   File_System_Units : constant String :=
     "ada.directories" & ASCII.LF & "gnat.os_lib" & ASCII.LF & "gnat.directory_operations" & ASCII.LF
     & "ada.streams.stream_io" & ASCII.LF & "ada.text_io" & ASCII.LF
     & "ada.sequential_io" & ASCII.LF & "ada.direct_io" & ASCII.LF
     & "ada.wide_text_io" & ASCII.LF & "ada.wide_wide_text_io" & ASCII.LF
     --  GNAT.OS_Lib's own implementation and the C library binding the
     --  runtime uses, and the directory iterator's child.
     & "system.os_lib" & ASCII.LF & "system.crtl" & ASCII.LF & "gnat.directory_operations.iteration";

   --  The name resolver the guards share (Name_Resolution) still reads
   --  each of its samples -- an alias, a use clause, a renaming the source
   --  writes, a name an ancestor holds -- as it did: a resolver gone wrong
   --  would weaken every guard that follows names at once, and pass.
   procedure Check_Name_Resolution is separate;

   --  GNAT's Ada.Directories reads a path's text with a 256-character
   --  component limit on Windows (Name_Error past it): leaves, parents and
   --  joins go through Files.IO.Fs_Primitives (Hostkit.Path_Text) or
   --  Hostkit.Fs.Join. Simple_Name of a search entry is fine, written with
   --  its Directory_Entry name.
   procedure Check_Path_Text_Calls is separate;

   --  Every flush goes through Files.IO.Durability, where the suite can make
   --  one fail on every host: a Hostkit.Durability.Sync_* call elsewhere in
   --  src/ is a flush no test can fail.
   procedure Check_Durability_Calls is separate;

   --  GNAT's Windows runtime refuses a path past 260 characters before
   --  Windows is asked -- in Ada.Directories, GNAT.OS_Lib,
   --  GNAT.Directory_Operations and System.File_IO (Stream_IO and Text_IO
   --  Open and Create) alike -- so a folder deep enough could be listed but
   --  not opened, copied or deleted. By-path file-system calls in src/ go
   --  through Files.IO.Fs_Primitives or Hostkit (Fs, Regular_Files,
   --  Directory_Listing, Path_Text), which reach any depth. A package
   --  renaming one of these units is read as the unit, and a use clause for
   --  one is refused: it would hide the calls.
   procedure Check_Raw_File_System_Calls is separate;

   --  The model caches its visible rows (Support.Ensure_Visible_Map); a
   --  subprogram that writes the items, their order, the filter or the
   --  search flag must drop the cache (Invalidate_Visible) or every lookup
   --  after it serves the old rows. Checked per top-level subprogram of each
   --  files-model*.adb (a subunit is one), comments stripped, whitespace run
   --  together so a call split over lines is still seen.
   procedure Check_Visible_Cache_Invalidation is separate;

   --  A handler that catches everything and carries on must say what it
   --  caught (Files.Diagnostics.Note), or a failure vanishes without a trace
   --  even with FILES_DIAGNOSTICS set: a "when others" exception handler in
   --  src/ either raises or names its occurrence and notes it. Files.Diagnostics
   --  and Files.Environment (which Note is built on) are exempt. The note (or
   --  other hand-on) must be a top-level statement of the handler, run on every
   --  path: one inside an if, case, loop or block leaves the other paths silent,
   --  and only a call of Diagnostics.Note itself counts (not Footnote (E, ...)).
   procedure Check_Swallowing_Handlers is separate;

   procedure Check_Localization_Usage is separate;

   procedure Check_Filetype_Detection_Order is separate;

   --  The units that reach the filesystem or start processes: event
   --  translation, the model and rendering import none of them (Hostkit and
   --  its children are the platform layer: spawning, shells, file metadata).
   --  Each is a unit-name prefix, so children are caught too, and the with
   --  clauses are parsed rather than matched as text, so "with Ada.Text_IO,
   --  Ada.Directories;" or a clause split over lines cannot slip through.
   Filesystem_Units : constant String_List :=
     [To_Unbounded_String ("Hostkit"),
      To_Unbounded_String ("Ada.Directories"),
      To_Unbounded_String ("Ada.Streams.Stream_IO"),
      To_Unbounded_String ("Ada.Text_IO"),
      To_Unbounded_String ("Ada.Wide_Text_IO"),
      To_Unbounded_String ("Ada.Wide_Wide_Text_IO"),
      To_Unbounded_String ("Ada.Direct_IO"),
      To_Unbounded_String ("Ada.Sequential_IO"),
      To_Unbounded_String ("Text_IO"),
      To_Unbounded_String ("Direct_IO"),
      To_Unbounded_String ("Sequential_IO"),
      To_Unbounded_String ("GNAT.OS_Lib"),
      To_Unbounded_String ("System.OS_Lib"),
      To_Unbounded_String ("GNAT.Directory_Operations"),
      To_Unbounded_String ("GNAT.Expect"),
      To_Unbounded_String ("GNAT.Sockets"),
      To_Unbounded_String ("Ada.Command_Line"),
      To_Unbounded_String ("Ada.Environment_Variables"),
      To_Unbounded_String ("Interfaces.C"),
      --  System covers its children: addresses, storage, machine code.
      To_Unbounded_String ("System")];
   No_Units : constant String_List := [1 .. 0 => <>];

   procedure Check_Event_Translation_Contract is separate;

   --  The commands are named without the model (Files.Commands), so input
   --  translation does not depend on it; what needs the model is in
   --  Files.Commands.Status and Files.Controller.Execute_Pure_Command. The
   --  model holds the palette's and the settings panel's state; the window
   --  layer (Files.Overlays) draws and localizes them.
   procedure Check_Command_And_Overlay_Layers is separate;

   package Unit_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type => String, Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

   --  The leaf units every layer may use (CLAUDE.md's list), and Files
   --  itself, whose spec every unit of the family brings in.
   Leaf_Units : constant String_List :=
     [To_Unbounded_String ("files"),
      To_Unbounded_String ("files.types"),
      To_Unbounded_String ("files.text_case"),
      To_Unbounded_String ("files.name_parts"),
      To_Unbounded_String ("files.text_basics"),
      To_Unbounded_String ("files.text_encoding"),
      To_Unbounded_String ("files.preference_types"),
      To_Unbounded_String ("files.ui_types"),
      To_Unbounded_String ("files.command_reasons"),
      To_Unbounded_String ("files.file_system_types"),
      To_Unbounded_String ("files.path_checks"),
      To_Unbounded_String ("files.protocol_names"),
      To_Unbounded_String ("files.hex_text"),
      To_Unbounded_String ("files.timing"),
      To_Unbounded_String ("files.calendar_days"),
      To_Unbounded_String ("files.environment"),
      To_Unbounded_String ("files.diagnostics"),
      To_Unbounded_String ("files.file_identities"),
      To_Unbounded_String ("files.extra_info"),
      To_Unbounded_String ("files.leaf_names"),
      To_Unbounded_String ("files.prompts"),
      To_Unbounded_String ("files.document_text"),
      To_Unbounded_String ("files.media_facts"),
      To_Unbounded_String ("files.folder_differences"),
      To_Unbounded_String ("files.print_types"),
      To_Unbounded_String ("files.sound_types"),
      To_Unbounded_String ("files.filter_terms"),
      To_Unbounded_String ("files.filter_terms.contents"),
      To_Unbounded_String ("files.regexp_builder"),
      To_Unbounded_String ("files.regexp_search"),
      To_Unbounded_String ("files.search_bar"),
      To_Unbounded_String ("files.folder_tree"),
      To_Unbounded_String ("files.breadcrumbs")];

   --  Whether Unit is one of Leaf_Units.
   function Is_Leaf_Unit (Unit : String) return Boolean is
     (for some Leaf of Leaf_Units => To_String (Leaf) = Unit);

   --  Whether Unit is Family or one of its descendants.
   function In_Family (Unit, Family : String) return Boolean is
     (Unit = Family or else Starts_With (Unit, Family & "."));

   --  Every library unit among Paths (Specs: each .ads) and the units its
   --  spec, body and subunits name in with clauses, one a line (Withs): a
   --  subunit's withs are its owner's, the nearest enclosing unit with a
   --  spec. Text_Of gives each path's source, so a sample world can be read
   --  as src/ is.
   procedure Read_Withs_Of
     (Paths   : Project_Tools.Files.Path_List;
      Text_Of : not null access function (Path : String) return String;
      Withs   : out Unit_Maps.Map;
      Specs   : out Key_Sets.Set) is separate;

   --  Read_Withs_Of over every Ada source in src/.
   procedure Read_Src_Withs (Withs : out Unit_Maps.Map; Specs : out Key_Sets.Set) is separate;

   --  Walk the with closure from each unit of Starts through With_Map (each
   --  unit's withs, one a line): a unit reached brings its parents with it,
   --  as a child's spec brings in its parent's, so they are reached too.
   --  Each library unit (Units_With_Spec) reached that Allowed refuses is
   --  passed to Refused with the path that reaches it, and not followed;
   --  Count is how many units were reached.
   procedure Walk_With_Closure
     (With_Map        : Unit_Maps.Map;
      Units_With_Spec : Key_Sets.Set;
      Starts          : Key_Sets.Set;
      Allowed         : not null access function (Unit : String) return Boolean;
      Refused         : not null access procedure (Unit, Path : String);
      Count           : out Natural) is separate;

   --  Whether Walk_With_Closure refuses something in a sample world, Text's
   --  "unit:withed" lines (every unit named a library unit), walked from the
   --  units of Family.
   function Closure_Sample_Refuses
     (Text    : String;
      Family  : String;
      Allowed : not null access function (Unit : String) return Boolean) return Boolean is separate;

   --  The one layer-closure guard: the with closure from every unit of
   --  Family (its specs, bodies and subunits, and each one's parents) may
   --  reach only what Allowed takes; a unit past it is reported, with the
   --  chain that reaches it, as "<Layer> reaches <unit>, which is <Past>".
   --  Samples are held to the walk first, and a closure smaller than Floor
   --  reports the scan broken rather than pass for nothing.
   procedure Check_Layer_Closure
     (Guard   : String;
      Family  : String;
      Layer   : String;
      Past    : String;
      Allowed : not null access function (Unit : String) return Boolean;
      Samples : Guard_Sample_List;
      Floor   : Natural) is separate;

   --  Files.Jobs imports nothing but its own family, Files.IO and the leaf units.
   procedure Check_Job_Layer is separate;

   --  Files.File_System reaches, however indirectly, only its own family,
   --  Files.Jobs, Files.IO, Files.Images, the item records and lists, the
   --  type maps, Files.Paste and the leaf units: never Files.Settings, as it
   --  classifies items by Files.File_Types.Classification alone.
   procedure Check_File_System_Closure is separate;

   --  No rendering unit calls a Files.Model subprogram that takes the
   --  Window_Model "in out"; the mutators are read from the model's specs: a
   --  subprogram taking the Window_Model "in out", "aliased in out", "out"
   --  (Model.Initialize) or by access. A files-interaction* unit is refused
   --  more: any subprogram outside Files.Controller that takes the model "in
   --  out" (an operation, a refresh, an overlay's edit). The window's input
   --  steps (every subunit of Files.Application.Windows but drawing a frame,
   --  the smoke scenarios, the folder watch, closing a window and sharing
   --  settings) are refused the same; drawing a frame, the watch, closing
   --  and the event loop itself reach past the controller only the window's
   --  polls (Window_Polls, itself checked: named setters alone), a
   --  background read's step (Refresh.Advance, Resume_Owed), the watch's
   --  Operations.Refresh_If_Changed, the stateful overlays' frames and
   --  adopting another window's settings.
   --
   --  A name is read as Ada's visibility reads it, in the checked unit and
   --  then each ancestor ("Model." and "Refresh." in a unit of Files are
   --  Files.Model. and Files.Refresh.; a bare Release_Window_Jobs in a
   --  subunit of Files.Application.Windows is that unit's own), and a use
   --  clause naming, among any of the names it lists, a unit owning a
   --  refused subprogram, or a renaming of one, is refused too -- also in
   --  the checked units' ancestors (Files, Files.Application, the window
   --  layer's parent spec and body), whose use clauses and renamings the
   --  checked units see into. The check reports itself broken rather than
   --  pass for nothing when a loop finds too few files, a named input step
   --  (handle_keyboard, handle_mouse, dispatch_click_action, fire_key) is not
   --  among those it checked, or its list past the controller is no longer
   --  than the model's own mutators; and it reports an allow list (the
   --  event loop's steps, the polls' setters) that has grown to cover what
   --  must stay refused (Refresh.Start, Reinstall_Listing, Owe_In_Flight,
   --  Operations.Refresh, an operation, Model.Set_Error) or names what no
   --  longer takes the model.
   procedure Check_Rendering_Model_Reads is separate;

   --  The test suite steers a few behaviours through FILES_TEST_* variables
   --  (no volume trash, its scratch area). The shipped program reads them
   --  too, so they stay in the units listed here: a new one is a decision,
   --  not a convenience.
   --  Test hooks are environment variables named FILES_TEST_*, read only in
   --  the listed files. FILES_TRASH_BACKEND is no test hook -- production
   --  reads it, to force another host's trash layout -- but the suite leans
   --  on it to run the Windows and macOS backends on Linux, so it is held to
   --  the same rule: one known reader. A second one would let the override
   --  switch production behaviour where nobody reviewed it. Either name built
   --  in pieces -- joined literals or characters, in parentheses or
   --  qualified, or a string constant or variable of any unit in src/
   --  (aliased, constrained, in a list, renamed, split over lines) joined to
   --  one -- counts as read, and so does either name in any letter case:
   --  Windows looks variables up regardless of case.
   procedure Check_Test_Hooks is separate;

   --  A test that arms a process-wide test hook (Refuse_Next_Launch,
   --  Fail_Stage_Sync, Set_Unavailable (True), ...) disarms it on its failure
   --  path too: an exception handler of the test (or of the block right after
   --  the arming) that calls the matching disarm, directly or through a
   --  procedure of the test's own, or an object of a Limited_Controlled guard
   --  whose Finalize does. Otherwise a failing assertion leaves the hook armed
   --  and the tests after it fail for no reason of their own.
   --
   --  What counts as a hook: a Testing procedure that changes state outside
   --  its parameters (each of mode in, or an access to a subprogram: a
   --  callback handed over is a hook installed), and any Testing subprogram,
   --  a function or one with "out" parameters included, whose own body (its
   --  nested subprograms' too) assigns an object it does not declare, calls
   --  a setter (Set_*) or an arming procedure on what it does not own, or
   --  arms a paired hook, and one whose arming-looking name (Fail_*,
   --  Refuse_*, ...) its body renames from elsewhere. Each Testing unit is
   --  keyed by its full name; every hook is paired with its disarm (by arity
   --  where an overload on the test's own object arms nothing), listed as
   --  arming one object, or listed as leaving nothing armed. The disarm on
   --  the failure path is in a handler arm that catches a failed assertion
   --  ("others", or AUnit's Assertion_Error), not one for another exception;
   --  the check refuses to pass for nothing when it finds too few test bodies.
   procedure Check_Test_Hook_Disarms is separate;

   --  A stage made with Files.Jobs.Context.Create_Stage is removed with
   --  Discard_Stage, which drops its record with it: a test that deletes one
   --  with Delete_Permanently or Delete_Tree leaves a record behind for the
   --  sweep, and the tests after it, to trip over.
   procedure Check_Test_Stage_Removal is separate;

   --  A link a test makes that the host may refuse (a symbolic link without
   --  the privilege on Windows, any link on a FAT volume) says so when it is
   --  refused: Files_Suite.Support.Disk.Link_Not_Made fails on Linux and
   --  skips elsewhere. An Assert of the link fails where the host merely
   --  takes no links; a result dropped or tested without a report checks
   --  nothing there and says nothing about it.
   procedure Check_Test_Link_Routing is separate;

   --  A production spec's public part holds only what production code
   --  calls: a subprogram declared there that no source in src/ names but
   --  its own unit (the spec's other uses of it, the body and its
   --  subunits) is the suite's, and belongs in the private part, reached
   --  through a *.Testing child in tests/tests/src. The exceptions are the
   --  ones CLAUDE.md names: a unit's own interface production happens not
   --  to call yet.
   --
   --  A use is found by resolved name: written qualified or through a
   --  renaming, made direct by a use clause, bare in a child or subunit, or
   --  inherited by a type derived elsewhere. A word that is no call -- a
   --  declaration, a parameter, component or object of that name, a
   --  named-association formal, a pragma's argument, a subprogram's "end
   --  Name", or a bare word the source itself declares as an object or a
   --  subprogram of its own -- names nothing; an overriding operation is
   --  called by dispatch and is exempt. A bare word names the nearest of its
   --  unit and ancestors that declares a subprogram of that name. A use
   --  counts for an overload only when it passes as many parameters as that
   --  overload takes (a name passed as an argument, Foo (Bar), is a call
   --  passing none; a use with arguments counts for a parameterless
   --  function, whose result it may index, only when no overload takes
   --  them); among overloads taking as many, it counts only for one whose
   --  formals its named associations name and whose parameter types no
   --  argument's known type rules out -- an argument's type known only from
   --  an object or parameter declared in the nearest subprogram body around
   --  the use that declares the name (a loop parameter's never), or from a
   --  call of a src/ function named in full or resolved through the unit's
   --  own scopes; one it cannot tell counts for every overload. So an
   --  overload only the suite calls is refused beside a namesake production
   --  calls, and a use in the spec's own private part keeps nothing public.
   procedure Check_Test_Only_Api is separate;

   --  Every subunit (a file opening "separate (P)") is named after its
   --  parent and itself, and its parent's body declares its stub: a stub
   --  removed with its routine's registration, or a file renamed, leaves a
   --  subunit gprbuild never compiles, and the code it holds is gone
   --  without a word.
   procedure Check_Orphan_Subunits is separate;

   --  Every share/locales catalog takes the {arguments} the default
   --  locale's message takes, checked by messages' catalog_check: a
   --  placeholder dropped in translation renders without its value.
   procedure Check_Locale_Catalog_Arguments is separate;

   procedure Check_Crate_Structure is separate;

   procedure Check_Application_CLI_Surface is separate;

   procedure Check_Executable_CLI_Help is separate;

   procedure Check_Desktop_Runtime_Contract is separate;

   procedure Check_Rendering_Architecture is separate;

   procedure Check_Icon_Assets is separate;

   --  files used to carry a per-OS body tree of its own -- trash, volumes,
   --  metadata syscalls, the directory watch, the host locale -- selected by a
   --  Source_Dirs case per host. All of it differs only because the host
   --  differs, which is hostkit's charter, and it lives there now; hostkit's own
   --  checker guards those bodies on the hosts where they are real.
   --
   --  What is left to guard here is that the tree does not come back: a per-OS
   --  directory reappearing in files means the split is being re-litigated one
   --  file at a time, which is how there came to be two of them in one
   --  application in the first place.
   procedure Check_Platform_Bodies is separate;

   procedure Check_Packaging_Metadata is separate;

   --  Test coverage by area: each suite must keep registering tests. A check
   --  that only looked for a package name in the suite text was satisfied by
   --  a with clause alone; a suite that lost its tests now fails here.
   procedure Check_Test_Subsystem_Coverage is separate;

   --  Ada.Characters.Handling.To_Lower maps Latin-1, so on UTF-8 text it
   --  rewrites lead bytes (0xC0 .. 0xDE): "Ä" (C3 84) becomes E3 84. src/
   --  lower-cases with Files.Text_Case.To_Lower_Ascii (tokens, keys, MIME types,
   --  extensions) or Files.Text_Case.Fold_Case (what a person reads), never that.
   procedure Check_Ascii_Lowercasing is separate;

   --  Recovery and job units decide what to remove or forget by whether an
   --  entry is gone. Hostkit's Kind_Of and Is_Link answer "not there" for a
   --  lookup the host refused too, so negating Exists or Entry_Exists there
   --  takes EACCES or EIO for absence and drops the only pointer to a staged
   --  or preserved entry. They ask Entry_Is_Absent (gone for sure) instead,
   --  and a kind test (Directory_Exists, File_Exists) for validity.
   procedure Check_Refused_Is_Not_Absent is separate;

   type Check_Procedure is access procedure;

   --  A check and the name a run reports it by.
   type Named_Check is record
      Name  : Unbounded_String;
      Check : Check_Procedure;
   end record;

   function Named (Name : String; Check : Check_Procedure) return Named_Check is
     (Name => To_Unbounded_String (Name), Check => Check);

   --  Every check of the tree, in the order they run. Each runs even when one
   --  before it found a problem; the build waits for all of them.
   Checks : constant array (Positive range <>) of Named_Check :=
     [Named ("Check_Project_Text_Files", Check_Project_Text_Files'Access),
      Named ("Check_GNATdoc_Comments", Check_GNATdoc_Comments'Access),
      Named ("Check_AUnit_Test_Registration", Check_AUnit_Test_Registration'Access),
      Named ("Check_Test_Subsystem_Coverage", Check_Test_Subsystem_Coverage'Access),
      Named ("Check_Ada_Only_Tooling", Check_Ada_Only_Tooling'Access),
      Named ("Check_Localization_Usage", Check_Localization_Usage'Access),
      Named ("Check_Clock_Arithmetic", Check_Clock_Arithmetic'Access),
      Named ("Check_Environment_Access", Check_Environment_Access'Access),
      Named ("Check_Path_Text_Calls", Check_Path_Text_Calls'Access),
      Named ("Check_Durability_Calls", Check_Durability_Calls'Access),
      Named ("Check_Raw_File_System_Calls", Check_Raw_File_System_Calls'Access),
      Named ("Check_Visible_Cache_Invalidation", Check_Visible_Cache_Invalidation'Access),
      Named ("Check_Swallowing_Handlers", Check_Swallowing_Handlers'Access),
      Named ("Check_Shared_Package_State", Check_Shared_Package_State'Access),
      Named ("Check_Host_Questions", Check_Host_Questions'Access),
      Named ("Check_Standard_Buttons", Check_Standard_Buttons'Access),
      Named ("Check_Filetype_Detection_Order", Check_Filetype_Detection_Order'Access),
      Named ("Check_Event_Translation_Contract", Check_Event_Translation_Contract'Access),
      Named ("Check_Test_Hooks", Check_Test_Hooks'Access),
      Named ("Check_Test_Hook_Disarms", Check_Test_Hook_Disarms'Access),
      Named ("Check_Test_Stage_Removal", Check_Test_Stage_Removal'Access),
      Named ("Check_Name_Resolution", Check_Name_Resolution'Access),
      Named ("Check_Test_Link_Routing", Check_Test_Link_Routing'Access),
      Named ("Check_Test_Only_Api", Check_Test_Only_Api'Access),
      Named ("Check_Orphan_Subunits", Check_Orphan_Subunits'Access),
      Named ("Check_Command_And_Overlay_Layers", Check_Command_And_Overlay_Layers'Access),
      Named ("Check_Job_Layer", Check_Job_Layer'Access),
      Named ("Check_File_System_Closure", Check_File_System_Closure'Access),
      Named ("Check_Rendering_Model_Reads", Check_Rendering_Model_Reads'Access),
      Named ("Check_Crate_Structure", Check_Crate_Structure'Access),
      Named ("Check_Application_CLI_Surface", Check_Application_CLI_Surface'Access),
      Named ("Check_Rendering_Architecture", Check_Rendering_Architecture'Access),
      Named ("Check_Icon_Assets", Check_Icon_Assets'Access),
      Named ("Check_Platform_Bodies", Check_Platform_Bodies'Access),
      Named ("Check_Packaging_Metadata", Check_Packaging_Metadata'Access),
      Named ("Check_CLDR_Importer", Check_CLDR_Importer'Access),
      Named ("Check_Locale_Catalog_Arguments", Check_Locale_Catalog_Arguments'Access),
      Named ("Check_Ascii_Lowercasing", Check_Ascii_Lowercasing'Access),
      Named ("Check_Refused_Is_Not_Absent", Check_Refused_Is_Not_Absent'Access)];

begin
   if not Project_Tools.Files.File_Exists (Root & "/files.gpr") then
      Put_Line (Standard_Error, "check_all must be run from the files project root or tools directory");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   Require_Command ("alr");
   Run_Check ("Require_Alire_GNAT_15", Require_Alire_GNAT_15'Access);

   Project_Tools.Files.Write_Text_File (Combined_Suite, Suite_Sources);
   Project_Tools.Files.Write_Text_File (Combined_Check_All, Check_All_Sources);

   --  "--only <Check_Name>" runs that one check of the tree and stops: no
   --  build and no suite, for working on a check or on what it reports.
   if Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument (1) = "--only" then
      declare
         Found : Boolean := False;
      begin
         for Item of Checks loop
            if To_String (Item.Name) = Ada.Command_Line.Argument (2) then
               Found := True;
               Run_Check (To_String (Item.Name), Item.Check);
            end if;
         end loop;
         Cleanup_Temps;
         if not Found then
            Put_Line (Standard_Error, "check_all: no check named " & Ada.Command_Line.Argument (2));
            Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         elsif not Problems_Found ("the end of " & Ada.Command_Line.Argument (2)) then
            Put_Line (Ada.Command_Line.Argument (2) & " passed");
            Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
         end if;
         return;
      end;
   end if;

   for Item of Checks loop
      Run_Check (To_String (Item.Name), Item.Check);
   end loop;
   if Problems_Found ("the build") then
      Cleanup_Temps;
      return;
   end if;
   --  Non-interactive (a stale lockfile must not stop on a prompt) and at the
   --  development profile for every crate: a release build of the siblings
   --  (guikit at -O3) runs the compiler out of memory on a small machine.
   Run ("files build", Root, Alr,
        [new String'("-n"), new String'("build"), new String'("--profiles=*=development")]);
   Run_Check ("Check_Executable_CLI_Help", Check_Executable_CLI_Help'Access);
   Run_Check ("Check_Desktop_Runtime_Contract", Check_Desktop_Runtime_Contract'Access);
   if Problems_Found ("the suite") then
      Cleanup_Temps;
      return;
   end if;
   Run ("top-level tests build", Root & "/tests", Alr,
        [new String'("-n"), new String'("build"), new String'("--profiles=*=development")]);
   --  CI has just run the suite with its own settings (a small stack among
   --  them) and passes --skip-suite rather than run it a second time.
   if not (Ada.Command_Line.Argument_Count >= 1 and then Ada.Command_Line.Argument (1) = "--skip-suite") then
      Run ("top-level AUnit tests", Root & "/tests", "./bin/tests", []);
   end if;
   Cleanup_Temps;
   Put_Line ("files project checks passed");
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
exception
   when E : Program_Error =>
      --  The build steps report themselves and raise Program_Error; a
      --  Program_Error from anywhere else is a failure too, never a pass.
      Cleanup_Temps;
      if Ada.Exceptions.Exception_Message (E) /= "" then
         Put_Line (Standard_Error, "files project checks failed: " & Ada.Exceptions.Exception_Information (E));
      end if;
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   when E : others =>
      Cleanup_Temps;
      Put_Line
        (Standard_Error,
         "files project checks failed: " & Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Check_All;

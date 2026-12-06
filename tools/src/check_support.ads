with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with GNAT.OS_Lib;

with Project_Tools.Ada_Source;
with Project_Tools.Ada_Source.Tokens;
with Project_Tools.Files;
with Project_Tools.Processes;
with Tool_Paths;
use Project_Tools.Ada_Source;

--  What check_all's checks share: where the project is, how a problem is
--  reported (Report, counted into Problems, and the run's exit status set),
--  a guard's self-test samples (Require_Tells_Apart), the Require_* guards
--  that report and carry on, the sources of src/ listed and read once, and
--  the combined suite and check_all texts the checks search. Check_All's
--  body runs the checks; each check is a subunit of it.
package Check_Support is
   use Ada.Strings.Unbounded;

   Max_Line_Length : constant Natural := 120;

   --  @return The project root.
   function Project_Root return String renames Tool_Paths.Project_Root;

   Root : constant String := Project_Root;

   --  Problems found so far. A check reports each one it finds (Report) and
   --  carries on, so one run lists them all; the run fails once, after the
   --  last check and before the build and the suite.
   Problems : Natural := 0;

   --  Count Count problems that were reported elsewhere (a shared check of
   --  Project_Tools that prints its own), and fail the run.
   --
   --  @param Count How many problems were reported elsewhere.
   procedure Count_Problems (Count : Natural);

   --  Report one problem: Message on standard error, counted, and the run's
   --  exit status set to failure.
   --
   --  @param Message What a problem found is reported as.
   procedure Report (Message : String);

   --  A guard's self-test: source text, and whether the guard must flag it.
   --  Each guard holds its check to such samples before it reads a source,
   --  so a tokenizer or resolver change cannot silently turn it off.
   type Guard_Sample is record
      Text    : Unbounded_String;
      Flagged : Boolean;
   end record;

   --  A sample of Text the guard must flag (Flagged) or pass.
   --
   --  @param Text Source text.
   --  @param Flagged Whether the guard must flag Text.
   --  @return The sample.
   function Sample (Text : String; Flagged : Boolean) return Guard_Sample is
     ((Text => To_Unbounded_String (Text), Flagged => Flagged));

   type Guard_Sample_List is array (Positive range <>) of Guard_Sample;

   --  Report each of Samples Detect no longer tells apart: one Detect
   --  passes that should be flagged, or flags that should pass. Guard
   --  names the check, What the kind of sample ("sample", "spec sample"),
   --  Flagged_Is and Quiet_Is what each kind stands for in the report.
   --
   --  @param Guard The guard, named in a report.
   --  @param What The kind of sample, as a report names it.
   --  @param Samples The samples.
   --  @param Detect The guard's test of one sample's text.
   --  @param Flagged_Is What a flagged sample stands for.
   --  @param Quiet_Is What a passing sample stands for.
   procedure Require_Tells_Apart
     (Guard      : String;
      What       : String;
      Samples    : Guard_Sample_List;
      Detect     : not null access function (Text : String) return Boolean;
      Flagged_Is : String;
      Quiet_Is   : String);

   --  Run one check, Name for what it guards. A check reports each problem
   --  and carries on; an exception is one that could not finish (a missing
   --  prerequisite, a fault of its own), named and counted as one problem,
   --  and the next check runs.
   --
   --  @param Name What it names.
   --  @param Check The check run.
   procedure Run_Check (Name : String; Check : not null access procedure);

   --  Whether any check has reported a problem; if so, the run says how many
   --  and its exit status is already failure.
   --
   --  @param Before What the problems were found before, for the report.
   --  @return True when any check reported a problem.
   function Problems_Found (Before : String) return Boolean;

   --  The guards a check calls report and carry on, so one run lists every
   --  problem: these stand in for Project_Tools' Require_* guards, which
   --  print and raise Program_Error at the first one.

   --  Path's text, as it is (not only its code), must hold Pattern;
   --  reported as Message: Path otherwise, or when Path is missing.
   --
   --  @param Path The file (or unit body) the check reads.
   --  @param Pattern The text looked for.
   --  @param Message What a problem found is reported as.
   procedure Require_In_Text (Path : String; Pattern : String; Message : String);

   --  Every path of Paths names a file; each missing one is reported.
   --
   --  @param Paths The files that must exist.
   --  @param Message What a problem found is reported as.
   procedure Require_Present (Paths : Project_Tools.Files.Path_List; Message : String);

   --  Run one Project_Tools guard that prints every problem it finds itself
   --  and then raises Program_Error: counted as one problem, and the check
   --  that called it carries on with its next file.
   --
   --  @param Guard The guard, named in a report.
   procedure Guarded (Guard : not null access procedure);

   --  Project_Tools.Ada_Source's guard, as one that carries on: this
   --  homograph hides the use-visible one in every check.
   --
   --  @param Source_Path The source whose with clauses are read.
   --  @param Prefix The unit prefix the rule covers.
   --  @param Allowed The units allowed.
   --  @param Quiet Whether a passing check prints nothing.
   procedure Require_Only_Allowed_With_Clauses
     (Source_Path : String;
      Prefix      : String;
      Allowed     : String_List;
      Quiet       : Boolean := False);

   --  @param Name What it names.
   --  @return The temporary file's path, this process's own.
   function Temp_Path (Name : String) return String is
     (declare
         Image : constant String :=
           Integer'Image (GNAT.OS_Lib.Pid_To_Integer (GNAT.OS_Lib.Current_Process_Id));
      begin
         Project_Tools.Files.Temp_Dir & "/files-check-all-" & Image (Image'First + 1 .. Image'Last) & "-" & Name);

   --  The AUnit suite was split from one files_suite.adb into per-section
   --  bodies; contract checks search this combined snapshot so an assertion
   --  may live in any section. Written once at startup (see main body).
   Combined_Suite : constant String := Temp_Path ("combined-suite.txt");

   --  check_all's own source, this body and every subunit of it, as one
   --  text: the checks of its own exemptions find them in whichever file
   --  they are. Written once at startup (see main body).
   Combined_Check_All : constant String := Temp_Path ("combined-check-all.txt");

   Alr  : constant String := Project_Tools.Processes.Locate_Command ("alr");

   procedure Cleanup_Temps;

   --  @param Name What it names.
   --  @return Whether the line checks read it.
   function Is_Text_Project_File (Name : String) return Boolean;

   --  Build output directories, never walked by a tree check.
   Generated_Directories : constant Project_Tools.Files.Name_List :=
     [To_Unbounded_String ("bin"), To_Unbounded_String ("obj")];

   --  What a walk of the whole project leaves out at any depth: build
   --  output, Alire's own state (its lock and caches, in each crate), and
   --  the repository's metadata.
   Not_Project_Directories : constant Project_Tools.Files.Name_List :=
     [To_Unbounded_String ("bin"), To_Unbounded_String ("obj"), To_Unbounded_String ("alire"),
      To_Unbounded_String (".git")];

   --  Every directory right under Root but those Not_Project_Directories
   --  names: a walk over them reaches a folder added tomorrow, where a list
   --  of folders would not.
   --
   --  @return Those directories.
   function Top_Level_Directories return Project_Tools.Files.Path_List;

   --  The sources of src/ matching Pattern (a List_Tree pattern). Every
   --  scan of src/ lists its sources here, so each is held to one rule: a
   --  scan that finds fewer than Floor sources reports Guard's scan broken
   --  rather than pass for nothing.
   --
   --  @param Pattern The text looked for.
   --  @param Guard The guard, named in a report.
   --  @param Floor The fewest sources a working scan finds.
   --  @return The matching sources.
   function Src_Files
     (Pattern : String;
      Guard   : String;
      Floor   : Natural := 1)
      return Project_Tools.Files.Path_List;

   --  A source's bytes as they are on disk (Read_Raw_File), read once.
   --
   --  @param Path The file (or unit body) the check reads.
   --  @return Its bytes.
   function Src_Text (Path : String) return String;

   --  Every Ada source of src/, the sources Name_Resolution.Package_Aliases
   --  reads a package renaming in.
   --
   --  @return Every Ada source of src/.
   function Ada_Sources return Project_Tools.Files.Path_List is (Src_Files ("*.ad?", "Ada_Sources", Floor => 100));

   --  @param Name What it names.
   procedure Require_Command (Name : String);

   procedure Require_Alire_GNAT_15;

   --  @param Label What the run is called in its report.
   --  @param Dir The folder it runs in.
   --  @param Program The program run.
   --  @param Args Its arguments.
   --  @param Quiet Whether a passing check prints nothing.
   procedure Run
     (Label   : String;
      Dir     : String;
      Program : String;
      Args    : GNAT.OS_Lib.Argument_List;
      Quiet   : Boolean := False) renames Project_Tools.Processes.Run;

   --  @param Label What the run is called in its report.
   --  @param Dir The folder it runs in.
   --  @param Program The program run.
   --  @param Args Its arguments.
   --  @param Output_Path Where its output is written.
   --  @param Required_First Text the output must hold.
   --  @param Required_Second Further text the output must hold.
   procedure Run_And_Require_Output
     (Label           : String;
      Dir             : String;
      Program         : String;
      Args            : GNAT.OS_Lib.Argument_List;
      Output_Path     : String;
      Required_First  : String;
      Required_Second : String);

   --  Concatenate the aggregator and every split section body of the AUnit
   --  suite, so contract checks can assert against the suite as a whole.
   --  Every suite body, subunits included: a test moved into its own
   --  files_suite-<suite>-test_<name>.adb must still count.
   --
   --  @return The suite's text.
   function Suite_Sources return String;

   --  Concatenate check_all.adb and its subunits (check_all-*.adb), the
   --  helpers they share (check_support*.adb) and the name resolver
   --  (name_resolution*.adb).
   --
   --  @return Check_all's text.
   function Check_All_Sources return String;

   --  Visit every Ada source (".ads" and ".adb") under Path, build output
   --  skipped, but the one whose simple name is Except.
   --
   --  @param Path The file (or unit body) the check reads.
   --  @param Visit Called with each source's path.
   --  @param Except A source's simple name skipped, or "".
   procedure For_Each_Ada_Source
     (Path   : String;
      Visit  : not null access procedure (Path : String);
      Except : String := "");

   --  Text with its Ada comments removed, so a registration that is only
   --  mentioned in a comment, or commented out, does not count as one. With
   --  Blank_Strings the contents of string literals are spaces too, their
   --  quotes kept. The one Ada lexer, Project_Tools.Ada_Source.Tokens.
   --
   --  @param Text Source text.
   --  @param Blank_Strings Whether string literals' contents are blanked too.
   --  @return Text without its comments.
   function Code_Of (Text : String; Blank_Strings : Boolean := False) return String
     renames Project_Tools.Ada_Source.Tokens.Without_Comments;

   --  Whether a pattern spells a string literal: one that does is looked
   --  for in code with its strings kept, every other one with them blanked.
   --
   --  @param Pattern The text looked for.
   --  @return Whether Pattern holds a quote.
   function Quotes (Pattern : String) return Boolean is
     (Ada.Strings.Fixed.Index (Pattern, """") > 0);

   --  Require the sources in src/ whose names start with Prefix (".ads" and
   --  ".adb": a unit, its children and subunits) to name nothing from
   --  Package_Name but Allowed: qualified (Files.Folder_Size.Measuring.Cancel) or not
   --  (Folder_Size.Cancel, legal in a child of Files), comments ignored, and
   --  never through a use clause or a renaming of the package, which would
   --  let a name go unqualified. An allow-list: a new name is caught without
   --  being listed.
   --
   --  @param Prefix The unit prefix the rule covers.
   --  @param Package_Name The package whose names are allowed.
   --  @param Allowed The units allowed.
   --  @param Message What a problem found is reported as.
   --  @param Short_Too Whether a name written without its parent counts too.
   procedure Require_Only_Names_From
     (Prefix       : String;
      Package_Name : String;
      Allowed      : String_List;
      Message      : String;
      Short_Too    : Boolean := True);

   --  Require that the suite registers Routine. Only the registration is
   --  checked -- what the routine asserts is not -- so Message says what the
   --  routine is the test of, for a failure to name, and claims nothing more.
   --  Keyed to the routine's name, not to the text of an assertion message
   --  inside it: rewording a message does not break the guard, and a routine
   --  that is dropped or no longer registered does.
   --  (Check_AUnit_Test_Registration separately requires every declared
   --  routine to be registered.)
   --
   --  @param Routine Test procedure name, as registered with 'Access.
   --  @param Message What the routine tests, as a noun phrase.
   procedure Require_Registered_Routine (Routine : String; Message : String);

   --  The pattern is looked for in code only: a comment that names what a
   --  unit must not do (as this file's own comments do) is no violation.
   --
   --  @param Path The file (or unit body) the check reads.
   --  @param Pattern The text looked for.
   --  @param Message What a problem found is reported as.
   procedure Require_Not_Contains
     (Path    : String;
      Pattern : String;
      Message : String);

   --  The other way round: Path's code must say Pattern. For wiring that
   --  would otherwise be checked only by a name existing somewhere in src.
   --
   --  @param Path The file (or unit body) the check reads.
   --  @param Pattern The text looked for.
   --  @param Message What a problem found is reported as.
   procedure Require_Contains
     (Path    : String;
      Pattern : String;
      Message : String);

   --  Like Require_Contains, but the pattern may be in the unit whose body is
   --  Base_Path or in any of its subunits (Is_Subunit_Of: a child unit's
   --  body named <stem>-*.adb does not count): a call the guardrail asks for
   --  still counts once a split moves it into a subunit.
   --
   --  @param Base_Path The body of the unit family checked.
   --  @param Pattern The text looked for.
   --  @param Message What a problem found is reported as.
   procedure Require_Contains_In_Unit
     (Base_Path : String;
      Pattern   : String;
      Message   : String);

   --  Like Require_Not_Contains, but also scans every body of the unit family
   --  whose body is Base_Path -- its subunits and its child units' bodies,
   --  the sibling files named <stem>-*.adb. A guardrail expressed over a unit
   --  body therefore keeps covering code that has since been moved out into
   --  subunits or children, so a split never silently narrows its reach.
   --
   --  @param Base_Path The body of the unit family checked.
   --  @param Pattern The text looked for.
   --  @param Message What a problem found is reported as.
   procedure Require_Not_Contains_In_Unit
     (Base_Path : String;
      Pattern   : String;
      Message   : String);

   --  Like Require_Not_Contains_In_Unit, but Pattern is Ada read as tokens:
   --  a match is the same words, literals and delimiters in the same order,
   --  however they are laid out over lines or spaced, comments ignored. A
   --  guarded unit that no longer exists is refused too, so a guard cannot
   --  pass silently for want of a file to look in.
   --
   --  @param Base_Path The body of the unit family checked.
   --  @param Pattern The text looked for.
   --  @param Message What a problem found is reported as.
   procedure Require_No_Tokens_In_Unit
     (Base_Path : String;
      Pattern   : String;
      Message   : String);

   --  Refuse a string literal containing Text in the unit family whose body
   --  is Base_Path (as Require_Not_Contains_In_Unit scans it). The text
   --  checks blank a literal's contents unless their pattern holds a quote,
   --  so what only a literal can say -- a path, a message -- is looked for
   --  here.
   --
   --  @param Base_Path The body of the unit family checked.
   --  @param Text Source text.
   --  @param Message What a problem found is reported as.
   procedure Require_No_Literal_In_Unit
     (Base_Path : String;
      Text      : String;
      Message   : String);

   --  A guard's "must not say" rules as data, each a ban: what a source or
   --  unit family must not hold, and the message a match reports.
   --    * In_Code: Path's code (Require_Not_Contains);
   --    * In_Unit: the code of the unit family whose body is Path
   --      (Require_Not_Contains_In_Unit);
   --    * Unit_Tokens: the same family read as tokens (Require_No_Tokens_In_Unit);
   --    * Unit_Literal: a string literal in that family (Require_No_Literal_In_Unit).
   type Ban_Kind is (In_Code, In_Unit, Unit_Tokens, Unit_Literal);

   type Ban is record
      Kind    : Ban_Kind;
      Path    : Unbounded_String;
      Pattern : Unbounded_String;
      Message : Unbounded_String;
   end record;

   --  @param Kind Where the ban looks.
   --  @param Path The file (or unit body) the check reads.
   --  @param Pattern The text looked for.
   --  @param Message What a problem found is reported as.
   --  @return The ban.
   function Banned (Kind : Ban_Kind; Path, Pattern, Message : String) return Ban is
     ((Kind    => Kind,
       Path    => To_Unbounded_String (Path),
       Pattern => To_Unbounded_String (Pattern),
       Message => To_Unbounded_String (Message)));

   type Ban_List is array (Positive range <>) of Ban;

   --  Each of Bans held: a match reported with its message.
   --
   --  @param Bans The bans.
   procedure Require_None (Bans : Ban_List);

end Check_Support;

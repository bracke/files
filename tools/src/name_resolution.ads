with Project_Tools.Ada_Source.Tokens;
with Project_Tools.Files;
use Project_Tools.Ada_Source;

--  How check_all's guards read a name in a source: through the package
--  renamings and use clauses the source writes or sees, and the scopes Ada's
--  visibility looks in. One resolver, so a guard that follows names follows
--  them as every other does, and a fix to it is made once; check_all's
--  Check_Name_Resolution holds it to samples of each rule.
package Name_Resolution is

   --  Whether Toks (Index) is the word Text, Index within Toks (one outside
   --  is no word).
   --  @param Toks Tokens to read.
   --  @param Index Index to look at, perhaps outside Toks.
   --  @param Text The word, lower case.
   --  @return Whether the word is there.
   function Word_At (Toks : Tokens.Token_List; Index : Integer; Text : String) return Boolean is
     (Index >= Toks.First_Index and then Index <= Toks.Last_Index and then Tokens.Is_Word (Toks (Index), Text));

   --  Whether Toks (Index) is the symbol Text, Index within Toks.
   --  @param Toks Tokens to read.
   --  @param Index Index to look at, perhaps outside Toks.
   --  @param Text The symbol.
   --  @return Whether the symbol is there.
   function Symbol_At (Toks : Tokens.Token_List; Index : Integer; Text : String) return Boolean is
     (Index >= Toks.First_Index and then Index <= Toks.Last_Index and then Tokens.Is_Symbol (Toks (Index), Text));

   --  Whether Lines (LF-separated) holds Line.
   --  @param Lines Lines, LF-separated.
   --  @param Line The line looked for.
   --  @return Whether one of Lines is Line.
   function Has_Line (Lines, Line : String) return Boolean;

   --  Name with a leading alias of Aliases ("alias=unit" lines) read as its
   --  unit: "ad.compose" for "ad=ada.directories" is "ada.directories.compose";
   --  a leading "standard." is dropped.
   --  @param Name A dotted name, lower case.
   --  @param Aliases "alias=unit" lines.
   --  @return The name spelled out.
   function Spelled_Out (Name, Aliases : String) return String;

   --  The aliases of Aliases ("scope:alias=unit" lines) Unit sees -- its own
   --  and its parents' (a subunit calls through its parent's renaming), as
   --  "alias=unit" lines.
   --  @param Aliases "scope:alias=unit" lines (Package_Aliases).
   --  @param Unit A unit, lower case (Unit_Of_File).
   --  @return The "alias=unit" lines Unit sees.
   function Aliases_Seen_By (Aliases, Unit : String) return String;

   --  The use clauses the source at Path sees but does not write, as tokens:
   --  its own spec's (for a body) and its ancestors' specs' (their scope
   --  reaches it), and, for a subunit, its parent bodies' (a subunit
   --  inherits their context).
   --  @param Path A source in src/.
   --  @return The tokens of those use clauses, each ending in its ';'.
   function Uses_Seen_By (Path : String) return Tokens.Token_List;

   --  Every package in Sources that renames or instantiates one of Units (one a
   --  line, lower case), a "scope:alias=unit" line each, scope the unit
   --  declaring it: a renaming of a renaming counts too.
   --  @param Units Units to follow, lower case, one a line.
   --  @param Sources The sources to read (src/'s, Check_All.Ada_Sources).
   --  @return The "scope:alias=unit" lines.
   function Package_Aliases (Units : String; Sources : Project_Tools.Files.Path_List) return String;

   --  Visit every name a use clause in Toks lists, as written ("use A.B,
   --  C;" visits "a.b" and "c"): "use type T" makes only T's operators
   --  visible and is skipped; "use all type T" makes every primitive of T
   --  visible, and visits T with All_Type.
   --  @param Toks The source's tokens.
   --  @param Visit Called with each name (lower case, dotted), the index of
   --    its first token, and whether the clause is "use all type".
   --  @param First (Visit's) The index of the name's first token.
   --  @param All_Type (Visit's) Whether the clause is "use all type".
   procedure For_Each_Used_Name
     (Toks  : Tokens.Token_List;
      Visit : not null access procedure (Name : String; First : Positive; All_Type : Boolean));

   --  The units of Units a use clause in Toks names, directly, through an
   --  alias or after a use of a package leading to them ("use Ada.Streams;
   --  use Stream_IO;"); a use clause naming several is read whole. One a line.
   --  @param Toks The source's tokens.
   --  @param Aliases "alias=unit" lines (Aliases_Seen_By).
   --  @param Units Units to report, lower case, one a line.
   --  @param Prefixes Return instead the used packages that only lead to a
   --    unit of Units ("ada", "gnat", "ada.streams").
   --  @return The used units (or leading packages), one a line.
   function Used_Units
     (Toks     : Tokens.Token_List;
      Aliases  : String;
      Units    : String;
      Prefixes : Boolean := False) return String;

   --  Visit every name Toks spells -- a word with its dotted prefix, as
   --  "ada.directories.compose" -- spelled out: a leading alias (Aliases'
   --  "alias=unit" lines) read as its unit, and a name a use clause of a
   --  unit (or of a package leading to one, as "use Ada;") makes direct
   --  read with that package before it too. Names inside a
   --  with or use clause are not visited.
   --  @param Toks The source's tokens.
   --  @param Aliases "alias=unit" lines (Aliases_Seen_By).
   --  @param Units The units whose use clauses make their names direct.
   --  @param Visit Called with each spelling (lower case) and the index of
   --    the token after the name.
   --  @param Next (Visit's) The index of the token after the name.
   procedure For_Each_Resolved_Name
     (Toks    : Tokens.Token_List;
      Aliases : String;
      Units   : String;
      Visit   : not null access procedure (Name : String; Next : Positive));

   --  The first token of the dotted name whose last word is Toks (Last).
   --  @param Toks The source's tokens.
   --  @param Last Index of the name's last word.
   --  @return Index of its first word.
   function Name_Start (Toks : Tokens.Token_List; Last : Positive) return Positive;

   --  The package renamings Toks itself writes ("package Name renames
   --  Unit;"), as "alias=unit" lines to read beside Aliases_Seen_By's.
   --  @param Toks The source's tokens.
   --  @return The "alias=unit" lines.
   function Local_Aliases (Toks : Tokens.Token_List) return String;

   --  Name as the unit Unit sees it: a bare or partly qualified name is
   --  looked up in Unit and then in each of its ancestors, nearest first,
   --  as Ada's visibility does ("refresh.start" in a unit of Files is
   --  Files.Refresh.Start; a bare word in a subunit of Files.Application.
   --  Windows that unit's own). A name starting at Unit's root is taken as
   --  written, and so is one no scope holds.
   --  @param Name A dotted name, lower case.
   --  @param Unit The unit reading it, lower case (Unit_Of_File).
   --  @param Holds Whether Scope holds Name (Scope & "." & Name is what is
   --    meant).
   --  @return The name spelled out in full, or Name.
   function Resolved_In_Scope
     (Name  : String;
      Unit  : String;
      Holds : not null access function (Scope, Name : String) return Boolean) return String;

   --  For_Each_Resolved_Name with the file's own package renamings read as
   --  aliases too (Local_Aliases), and a call through a subprogram renaming
   --  the file writes ("procedure Make (...) renames Hostkit.Fs.Create_Link;"
   --  then "Make (...)") visited as the name it renames, each of its
   --  spellings, with the index after the renaming's own name.
   --  @param Toks The source's tokens.
   --  @param Aliases "alias=unit" lines (Aliases_Seen_By).
   --  @param Units The units whose use clauses make their names direct.
   --  @param Visit Called with each spelling (lower case) and the index of
   --    the token after the name.
   --  @param Next (Visit's) The index of the token after the name.
   procedure For_Each_Resolved_Call
     (Toks    : Tokens.Token_List;
      Aliases : String;
      Units   : String;
      Visit   : not null access procedure (Name : String; Next : Positive));

end Name_Resolution;

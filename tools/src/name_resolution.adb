with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Hash;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Unbounded;
with Project_Tools.Text;
use Project_Tools.Text;

package body Name_Resolution is
   use Ada.Strings.Unbounded;

   function Has_Line (Lines, Line : String) return Boolean is
     (Ada.Strings.Fixed.Index (ASCII.LF & Lines & ASCII.LF, ASCII.LF & Line & ASCII.LF) > 0);

   function Spelled_Out (Name, Aliases : String) return String is separate;

   function Aliases_Seen_By (Aliases, Unit : String) return String is separate;

   function Uses_Seen_By (Path : String) return Tokens.Token_List is separate;

   function Package_Aliases (Units : String; Sources : Project_Tools.Files.Path_List) return String is separate;

   procedure For_Each_Used_Name
     (Toks  : Tokens.Token_List;
      Visit : not null access procedure (Name : String; First : Positive; All_Type : Boolean)) is separate;

   function Used_Units
     (Toks     : Tokens.Token_List;
      Aliases  : String;
      Units    : String;
      Prefixes : Boolean := False) return String is separate;

   procedure For_Each_Resolved_Name
     (Toks    : Tokens.Token_List;
      Aliases : String;
      Units   : String;
      Visit   : not null access procedure (Name : String; Next : Positive)) is separate;

   function Name_Start (Toks : Tokens.Token_List; Last : Positive) return Positive is separate;

   function Local_Aliases (Toks : Tokens.Token_List) return String is separate;

   function Resolved_In_Scope
     (Name  : String;
      Unit  : String;
      Holds : not null access function (Scope, Name : String) return Boolean) return String is separate;

   procedure For_Each_Resolved_Call
     (Toks    : Tokens.Token_List;
      Aliases : String;
      Units   : String;
      Visit   : not null access procedure (Name : String; Next : Positive)) is separate;

end Name_Resolution;

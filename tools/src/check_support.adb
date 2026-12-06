with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Directories;
with Ada.Strings.Hash;
with Ada.Text_IO;

with Project_Tools.Text;
use Project_Tools.Text;

package body Check_Support is
   use Ada.Text_IO;

   package Tokens renames Project_Tools.Ada_Source.Tokens;

   procedure Count_Problems (Count : Natural) is
   begin
      if Count > 0 then
         Problems := Problems + Count;
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end Count_Problems;

   procedure Report (Message : String) is
   begin
      Put_Line (Standard_Error, Message);
      Count_Problems (1);
   end Report;

   procedure Require_Tells_Apart
     (Guard      : String;
      What       : String;
      Samples    : Guard_Sample_List;
      Detect     : not null access function (Text : String) return Boolean;
      Flagged_Is : String;
      Quiet_Is   : String)
   is
   begin
      for Index in Samples'Range loop
         if Detect (To_String (Samples (Index).Text)) /= Samples (Index).Flagged then
            Report
              ("check_all's " & Guard & " no longer tells its " & What & Natural'Image (Index)
               & (if Samples (Index).Flagged then " from " & Quiet_Is else " from " & Flagged_Is));
         end if;
      end loop;
   end Require_Tells_Apart;

   procedure Run_Check (Name : String; Check : not null access procedure) is
   begin
      Check.all;
   exception
      when E : others =>
         Report (Name & " stopped early: " & Ada.Exceptions.Exception_Information (E));
   end Run_Check;

   function Problems_Found (Before : String) return Boolean is
   begin
      if Problems > 0 then
         Put_Line
           (Standard_Error,
            "files project checks failed:" & Natural'Image (Problems) & " problem(s) found before " & Before);
      end if;
      return Problems > 0;
   end Problems_Found;

   procedure Require_In_Text (Path : String; Pattern : String; Message : String) is
   begin
      if not Project_Tools.Files.File_Exists (Path) or else not Project_Tools.Files.File_Contains (Path, Pattern) then
         Report (Message & ": " & Path);
      end if;
   end Require_In_Text;

   procedure Require_Present (Paths : Project_Tools.Files.Path_List; Message : String) is
   begin
      for Path of Paths loop
         if not Project_Tools.Files.File_Exists (To_String (Path)) then
            Report (Message & ": " & To_String (Path));
         end if;
      end loop;
   end Require_Present;

   procedure Guarded (Guard : not null access procedure) is
   begin
      Guard.all;
   exception
      when Program_Error =>
         Count_Problems (1);
   end Guarded;

   procedure Require_Only_Allowed_With_Clauses
     (Source_Path : String;
      Prefix      : String;
      Allowed     : String_List;
      Quiet       : Boolean := False)
   is
      procedure Guard is
      begin
         Project_Tools.Ada_Source.Require_Only_Allowed_With_Clauses (Source_Path, Prefix, Allowed, Quiet);
      end Guard;
   begin
      Guarded (Guard'Access);
   end Require_Only_Allowed_With_Clauses;

   procedure Cleanup_Temps is
   begin
      Project_Tools.Files.Delete_File_If_Present (Combined_Suite);
      Project_Tools.Files.Delete_File_If_Present (Combined_Check_All);
      Project_Tools.Files.Delete_File_If_Present (Temp_Path ("cldr.out"));
      Project_Tools.Files.Delete_File_If_Present (Temp_Path ("help-long.txt"));
      Project_Tools.Files.Delete_File_If_Present (Temp_Path ("help-short.txt"));
      Project_Tools.Files.Delete_File_If_Present (Temp_Path ("version.txt"));
      Project_Tools.Files.Delete_Tree (Temp_Path ("install-stage"));
      Project_Tools.Files.Delete_Tree (Temp_Path ("name-resolution"));
   exception
      when others => null;
   end Cleanup_Temps;

   function Is_Text_Project_File (Name : String) return Boolean is
   begin
      return Name = ".gitignore"
        or else Ends_With (Name, ".adb")
        or else Ends_With (Name, ".ads")
        or else Ends_With (Name, ".gpr")
        or else Ends_With (Name, ".c")
        or else Ends_With (Name, ".h")
        or else Ends_With (Name, ".toml")
        or else Ends_With (Name, ".catalog")
        or else Ends_With (Name, ".desktop")
        or else Ends_With (Name, ".icon")
        or else Ends_With (Name, ".manifest")
        or else Ends_With (Name, ".xml")
        or else Ends_With (Name, ".svg");
   end Is_Text_Project_File;

   function Top_Level_Directories return Project_Tools.Files.Path_List is
      Search : Ada.Directories.Search_Type;
      Item   : Ada.Directories.Directory_Entry_Type;
      Found  : Project_Tools.Files.Path_List (1 .. 256);
      Last   : Natural := 0;

      function Excluded (Name : String) return Boolean is
        (for some Skip of Not_Project_Directories => To_String (Skip) = Name);
   begin
      Ada.Directories.Start_Search
        (Search, Root, "", [Ada.Directories.Directory => True, others => False]);
      while Ada.Directories.More_Entries (Search) loop
         Ada.Directories.Get_Next_Entry (Search, Item);
         declare
            Name : constant String := Ada.Directories.Simple_Name (Item);
         begin
            if Name /= "." and then Name /= ".." and then not Excluded (Name) and then Last < Found'Last then
               Last := Last + 1;
               Found (Last) := To_Unbounded_String (Ada.Directories.Full_Name (Item));
            end if;
         end;
      end loop;
      Ada.Directories.End_Search (Search);
      return Found (1 .. Last);
   end Top_Level_Directories;

   --  The sources of src/ the checks read, listed once per pattern and read
   --  once per path in a run: a dozen checks walk the whole tree.
   package Path_List_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type => String, Element_Type => Project_Tools.Files.Path_List, Hash => Ada.Strings.Hash,
      Equivalent_Keys => "=", "=" => Project_Tools.Files."=");

   package Text_Maps is new Ada.Containers.Indefinite_Hashed_Maps
     (Key_Type => String, Element_Type => String, Hash => Ada.Strings.Hash, Equivalent_Keys => "=");

   Src_Listings : Path_List_Maps.Map;

   Src_Texts    : Text_Maps.Map;

   function Src_Files
     (Pattern : String;
      Guard   : String;
      Floor   : Natural := 1)
      return Project_Tools.Files.Path_List
   is
   begin
      if not Src_Listings.Contains (Pattern) then
         Src_Listings.Insert (Pattern, Project_Tools.Files.List_Tree (Root & "/src", Pattern, Generated_Directories));
      end if;
      declare
         Found : constant Project_Tools.Files.Path_List := Src_Listings.Element (Pattern);
      begin
         if Found'Length < Floor then
            Report (Guard & " found" & Natural'Image (Found'Length) & " sources matching src/" & Pattern
                    & "; the scan is broken");
         end if;
         return Found;
      end;
   end Src_Files;

   function Src_Text (Path : String) return String is
   begin
      if not Src_Texts.Contains (Path) then
         Src_Texts.Insert (Path, Project_Tools.Files.Read_Raw_File (Path));
      end if;
      return Src_Texts.Element (Path);
   end Src_Text;

   procedure Require_Command (Name : String) is
   begin
      Project_Tools.Processes.Require_Command
        (Name,
         Name & " is required for the files project check tool");
   end Require_Command;

   procedure Require_Alire_GNAT_15 is
      Output : Unbounded_String;
      Status : Integer;
   begin
      Status :=
        Project_Tools.Processes.Run_Status
          (Label   => "GNAT 15 version check",
           Dir     => Root,
           Program => Alr,
           Args    =>
             GNAT.OS_Lib.Argument_List'[1 => new String'("exec"),
              2 => new String'("--"),
              3 => new String'("gnatls"),
              4 => new String'("--version")],
           Output  => Output,
           Quiet   => True);

      if Status /= 0 then
         Report ("could not run `alr exec -- gnatls --version`");
      elsif Ada.Strings.Fixed.Index (To_String (Output), "GNATLS 15.") = 0 then
         Report ("wrong Ada compiler: files validation must use Alire GNAT 15; got: "
            & To_String (Output));
      end if;
   end Require_Alire_GNAT_15;

   procedure Run_And_Require_Output
     (Label           : String;
      Dir             : String;
      Program         : String;
      Args            : GNAT.OS_Lib.Argument_List;
      Output_Path     : String;
      Required_First  : String;
      Required_Second : String)
   is separate;

   function Suite_Sources return String is
      Dir    : constant String := Root & "/tests/tests/src";
      Result : Unbounded_String;
   begin
      for Path of Project_Tools.Files.List_Tree (Dir, "files_suite*.adb", Generated_Directories) loop
         Append (Result, Project_Tools.Text.Read_Text_File (To_String (Path)));
         Append (Result, ASCII.LF);
      end loop;
      return To_String (Result);
   end Suite_Sources;

   function Check_All_Sources return String is
      Dir    : constant String := Root & "/tools/src";
      Result : Unbounded_String;
      Patterns : constant Project_Tools.Files.Name_List :=
        [To_Unbounded_String ("check_all*.adb"), To_Unbounded_String ("check_support*.adb"),
         To_Unbounded_String ("name_resolution*.adb")];
   begin
      for Pattern of Patterns loop
         for Path of Project_Tools.Files.List_Tree (Dir, To_String (Pattern), Generated_Directories) loop
            Append (Result, Project_Tools.Text.Read_Text_File (To_String (Path)));
            Append (Result, ASCII.LF);
         end loop;
      end loop;
      return To_String (Result);
   end Check_All_Sources;

   procedure For_Each_Ada_Source
     (Path   : String;
      Visit  : not null access procedure (Path : String);
      Except : String := "") is
   begin
      for Source of Project_Tools.Files.List_Tree (Path, "*.ad[sb]", Generated_Directories) loop
         if Ada.Directories.Simple_Name (To_String (Source)) /= Except then
            Visit (To_String (Source));
         end if;
      end loop;
   end For_Each_Ada_Source;

   procedure Require_Only_Names_From
     (Prefix       : String;
      Package_Name : String;
      Allowed      : String_List;
      Message      : String;
      Short_Too    : Boolean := True)
   is separate;

   procedure Require_Registered_Routine (Routine : String; Message : String) is
      Code : constant String := Code_Of (To_String (Project_Tools.Text.Read_Text_File (Combined_Suite)));
   begin
      if Ada.Strings.Fixed.Index (Code, "(T, " & Routine & "'Access") = 0 then
         Report (Routine & ", " & Message & ", must stay registered");
      end if;
   end Require_Registered_Routine;

   procedure Require_Not_Contains
     (Path    : String;
      Pattern : String;
      Message : String) is
   begin
      --  A guard on a file that was renamed or split away guards nothing:
      --  say so, rather than pass.
      if not Project_Tools.Files.File_Exists (Path) then
         Report ("guarded file is missing: " & Path & " (" & Message & ")");
         return;
      end if;
      if Ada.Strings.Fixed.Index
          (Code_Of (To_String (Project_Tools.Text.Read_Text_File (Path)), Blank_Strings => not Quotes (Pattern)),
           Pattern) > 0
      then
         Report (Message);
      end if;
   end Require_Not_Contains;

   procedure Require_Contains
     (Path    : String;
      Pattern : String;
      Message : String) is
   begin
      if not Project_Tools.Files.File_Exists (Path)
        or else Ada.Strings.Fixed.Index
                  (Code_Of
                     (To_String (Project_Tools.Text.Read_Text_File (Path)), Blank_Strings => not Quotes (Pattern)),
                   Pattern) = 0
      then
         Report (Path & ": " & Message);
      end if;
   end Require_Contains;

   procedure Require_Contains_In_Unit
     (Base_Path : String;
      Pattern   : String;
      Message   : String)
   is separate;

   procedure Require_Not_Contains_In_Unit
     (Base_Path : String;
      Pattern   : String;
      Message   : String)
   is separate;

   procedure Require_No_Tokens_In_Unit
     (Base_Path : String;
      Pattern   : String;
      Message   : String)
   is separate;

   procedure Require_No_Literal_In_Unit
     (Base_Path : String;
      Text      : String;
      Message   : String)
   is separate;

   procedure Require_None (Bans : Ban_List) is
   begin
      for Item of Bans loop
         declare
            Path    : constant String := To_String (Item.Path);
            Pattern : constant String := To_String (Item.Pattern);
            Message : constant String := To_String (Item.Message);
         begin
            case Item.Kind is
               when In_Code      => Require_Not_Contains (Path, Pattern, Message);
               when In_Unit      => Require_Not_Contains_In_Unit (Path, Pattern, Message);
               when Unit_Tokens  => Require_No_Tokens_In_Unit (Path, Pattern, Message);
               when Unit_Literal => Require_No_Literal_In_Unit (Path, Pattern, Message);
            end case;
         end;
      end loop;
   end Require_None;

end Check_Support;

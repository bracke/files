separate (Check_All)
   procedure Check_Path_Text_Calls is
      use Tokens;
      All_Aliases : constant String := Package_Aliases (File_System_Units, Ada_Sources);

      --  Whether Toks call one of Ada.Directories' path-text functions
      --  (Simple_Name, Containing_Directory, Compose, Base_Name, Extension,
      --  Full_Name), however named: they read a path by the host's rules
      --  in ways that differ on Windows. Aliases are the package renamings
      --  the source sees.
      function Reads_Path_Text (Toks : Token_List; Aliases : String) return Boolean is
         Bad : Boolean := False;

         --  Simple_Name of a search entry, named Directory_Entry, is no path's text.
         function Of_Search_Entry (Next : Positive) return Boolean is
           (Next + 2 <= Toks.Last_Index
            and then Is_Symbol (Toks (Next), "(")
            and then Is_Word (Toks (Next + 1), "directory_entry")
            and then Is_Symbol (Toks (Next + 2), "=>"));

         procedure Check_Name (Name : String; Next : Positive) is
         begin
            if Name in "ada.directories.containing_directory" | "ada.directories.compose"
                     | "ada.directories.base_name" | "ada.directories.extension" | "ada.directories.full_name"
              or else (Name = "ada.directories.simple_name" and then not Of_Search_Entry (Next))
            then
               Bad := True;
            end if;
         end Check_Name;
      begin
         For_Each_Resolved_Name (Toks, Aliases, File_System_Units, Check_Name'Access);
         return Bad;
      end Reads_Path_Text;

      function Sample_Reads (Text : String) return Boolean is (Reads_Path_Text (Tokens_Of (Text), ""));

      procedure Check_File (Path : String) is
         --  The use clauses its spec, ancestors and parent bodies make
         --  direct here, then the source itself.
         Toks    : constant Token_List :=
           Token_Vectors."&" (Uses_Seen_By (Path), Tokens_Of (Project_Tools.Files.Read_Raw_File (Path)));
         Aliases : constant String := Aliases_Seen_By (All_Aliases, Unit_Of_File (Path));
      begin
         if Reads_Path_Text (Toks, Aliases) then
            Report (Path & ": reads a path with Ada.Directories (Simple_Name, Containing_Directory, Compose,"
               & " Base_Name, Extension, Full_Name); use Files.IO.Fs_Primitives or Hostkit.Fs.Join");
         end if;
      end Check_File;
   begin
      Require_Tells_Apart
        (Guard      => "Check_Path_Text_Calls",
         What       => "sample",
         Samples    =>
           [Sample ("N := Ada.Directories.Simple_Name (Path);", True),
            Sample ("D := Ada.Directories.Containing_Directory (Path);", True),
            Sample ("P := Ada.Directories.Compose (Dir, Name);", True),
            Sample ("B := Ada.Directories.Base_Name (Path);", True),
            Sample ("E := Ada.Directories.Extension (Path);", True),
            Sample ("F := Ada.Directories.Full_Name (Path);", True),
            Sample ("use Ada.Directories;" & ASCII.LF & "E := Extension (Path);", True),
            Sample ("N := Ada.Directories.Simple_Name (Directory_Entry => Item);", False),
            Sample ("E := Name_Parts.Extension (Path);", False),
            Sample ("B := Ada.Directories.Exists (Path);", False),
            Sample ("--  Ada.Directories.Full_Name (Path) would read the host's rules", False)],
         Detect     => Sample_Reads'Access,
         Flagged_Is => "a path-text call",
         Quiet_Is   => "no path-text call");
      for Item of Project_Tools.Files.List_Tree (Root & "/src", "*.ad?", Generated_Directories) loop
         Check_File (To_String (Item));
      end loop;
   end Check_Path_Text_Calls;

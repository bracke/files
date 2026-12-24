with Files_Suite.Listings;
with Files.Controller.Testing;
with Files.Model.Rename;
with Files.Model.Selection;
with Files.Operation_Results;
with Files.Operations.Editing;
with Files.Operations.History;
with Files.Prompts;
with Files.Types;
separate (Files_Suite.Commands)
   procedure Test_Select_Matching_And_Rename_Many (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Prompt_Kind;
      use type Files.Prompts.Rename_Problem;
      use type Files.Controller.Controller_Status;
      use type Files.Commands.Command_Id;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Ctrl_Alt : constant Guikit.Input.Modifier_Set :=
        [Guikit.Input.Control_Key | Guikit.Input.Alt_Key => True, others => False];
      Shift    : constant Guikit.Input.Modifier_Set := [Guikit.Input.Shift_Key => True, others => False];
      Load     : Files.File_System.Directory_Load_Result;
      Model    : Files.Model.Window_Model;
      Result   : Files.Controller.Controller_Result;

      function Names (A, B : String) return Files.Types.String_Vectors.Vector is
         V : Files.Types.String_Vectors.Vector;
      begin
         V.Append (Ada.Strings.Unbounded.To_Unbounded_String (A));
         V.Append (Ada.Strings.Unbounded.To_Unbounded_String (B));
         return V;
      end Names;

      function Renamed (Template : String; Problem : out Files.Prompts.Rename_Problem) return String is
         Got : constant Files.Types.String_Vectors.Vector :=
           Files.Prompts.Renamed (Names ("a.jpg", "b.png"), Template, Names ("c.txt", "Photo.png"), Problem);
      begin
         return Ada.Strings.Unbounded.To_String (Got (1)) & "|" & Ada.Strings.Unbounded.To_String (Got (2));
      end Renamed;

      Problem : Files.Prompts.Rename_Problem;
   begin
      --  The pattern and the names, by themselves.
      Assert (Files.Prompts.Matches ("Photo.JPG", "*.jpg"), "a glob matches in any case");
      Assert (not Files.Prompts.Matches ("photo.jpeg", "*.jpg"), "a glob matches the whole name");
      Assert (Files.Prompts.Matches ("a.png", "*.jpg; *.png"), "any of several patterns matches");
      Assert (Files.Prompts.Matches ("report-2024.txt", "2024"), "a plain word matches a name holding it");
      Assert (Files.Prompts.Matches ("ab.c", "a?.c") and then not Files.Prompts.Matches ("abb.c", "a?.c"),
              "? is one character");
      Assert (not Files.Prompts.Matches ("x", ""), "nothing typed matches nothing");
      Assert (Renamed ("Photo ##", Problem) = "Photo 01.jpg|Photo 02.png" and then Problem = Files.Prompts.No_Problem,
              "### numbers the names, each keeping its extension");
      Assert (Renamed ("*-old", Problem) = "a-old.jpg|b-old.png" and then Problem = Files.Prompts.No_Problem,
              "* is the old name without its extension");
      Assert (Renamed ("./_", Problem) = "a_jpg|b_png" and then Problem = Files.Prompts.No_Problem,
              "old/new replaces the text");
      Assert (Renamed ("x.txt", Problem) = "x.txt|x.txt" and then Problem = Files.Prompts.Rename_Duplicate,
              "two names alike are refused");
      Assert (Renamed ("photo", Problem) /= "" and then Problem = Files.Prompts.No_Problem,
              "photo.jpg and photo.png differ");
      Discard_Name : declare
         Got : constant String := Renamed ("Photo", Problem);
      begin
         Assert (Got = "Photo.jpg|Photo.png" and then Problem = Files.Prompts.Rename_Taken,
                 "a name another item has is refused");
      end Discard_Name;
      Assert (Renamed ("", Problem) = "a.jpg|b.png" and then Problem = Files.Prompts.Rename_Empty,
              "nothing typed renames nothing");

      --  Through the keyboard.
      Reset_Root;
      Write_File (Join (Root, "a.jpg"));
      Write_File (Join (Root, "b.JPG"));
      Write_File (Join (Root, "c.txt"));
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);

      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_S, Ctrl_Alt);
      Assert (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Select_Matching,
              "Ctrl+Alt+S asks for a pattern");
      Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "*.jpg"));
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Assert (Files.Model.Command_Palette.Result_Count (Model) = 1, "the prompt shows one row for a pattern");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return);
      Assert (Result.Command = Files.Commands.Select_Matching_Command, "Enter selects by the pattern");
      Assert (not Files.Model.Command_Palette.Is_Open (Model), "the prompt closes");
      Assert (Files.Model.Selection.Selected_Count (Model) = 2, "both pictures are selected, whatever their case");

      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_F2, Shift);
      Assert (Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Rename_Many,
              "Shift+F2 asks for the new names");
      Files_Suite.Support.Discard (Files.Controller.Append_Focused_Text (Model, "same.txt"));
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Assert (Files.Model.Command_Palette.Result_Count (Model) = 3,
              "the prompt shows each new name under its first row");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return);
      Assert (Result.Status = Files.Controller.Controller_Ignored and then Files.Model.Command_Palette.Is_Open (Model),
              "a rename that would give two items one name is not done");
      Files.Model.Command_Palette.Set_Query (Model, "Photo ##");
      Result := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return);
      Assert (Result.Command = Files.Commands.Rename_Many_Command, "Enter renames them");
      Assert (Ada.Directories.Exists (Join (Root, "Photo 01.jpg"))
                and then Ada.Directories.Exists (Join (Root, "Photo 02.JPG"))
                and then Ada.Directories.Exists (Join (Root, "c.txt")),
              "the two are numbered, each keeping its extension, and the third is left");
      Assert (not Ada.Directories.Exists (Join (Root, "a.jpg")), "the old names are gone");

      --  Names handed on within the selection: 1 to 2, 2 to 3, 3 to 4, and
      --  round (1 to 2, 2 to 3, 3 to 1); each undone whole.
      for Round in Boolean loop
         Reset_Root;
         for Digit in Character range '1' .. '3' loop
            --  Told apart by their sizes.
            Write_File (Join (Root, Digit & ".txt"), [1 .. 10 * (Character'Pos (Digit) - 48) => 'x']);
         end loop;
         Load := Files_Suite.Listings.Load_Directory (Root, Settings);
         Files.Model.Initialize (Model, Root, Load.Items, Root);
         Files.Model.Selection.Select_All_Visible (Model);
         Files.Model.Rename.Toggle (Model);
         declare
            New_Names : Files.Types.String_Vectors.Vector := Names ("2.txt", "3.txt");
            Last      : constant String := (if Round then "1.txt" else "4.txt");

            function Holds (Name : String; Digit : Positive) return Boolean is
              (Ada.Directories.Exists (Join (Root, Name))
               and then Natural (Ada.Directories.Size (Join (Root, Name))) / 10 = Digit);
         begin
            New_Names.Append (Ada.Strings.Unbounded.To_Unbounded_String (Last));
            Files.Model.Rename.Set_Texts (Model, New_Names);
            Assert (Files.Operations.Editing.Commit_Rename (Model, Settings).Status
                      = Files.Operation_Results.Operation_Success
                    and then Files.Model.Last_Error_Key (Model) = "", "every rename lands, round:" & Round'Image);
            Assert (Holds ("2.txt", 1) and then Holds ("3.txt", 2) and then Holds (Last, 3),
                    "each item has its new name");
            Load := Files_Suite.Listings.Load_Directory (Root, Settings);
            Assert (Natural (Load.Items.Length) = 3, "no scratch name is left");
            Assert (Files.Operations.History.Undo_Last (Model, Settings).Status
                      = Files.Operation_Results.Operation_Success, "undone at once");
            Assert (Holds ("1.txt", 1) and then Holds ("2.txt", 2) and then Holds ("3.txt", 3),
                    "each item has its old name again");
         end;
      end loop;
   end Test_Select_Matching_And_Rename_Many;

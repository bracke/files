with Files_Suite.Listings;
with Files.Controller.Testing;
with Files.Model.Selection;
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
   end Test_Select_Matching_And_Rename_Many;

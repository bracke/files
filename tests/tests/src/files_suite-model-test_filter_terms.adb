with Files.Filter_Terms.Contents;
with Files.Refresh.Testing;
with Files.Settings.Path_References.Testing;
with Files.File_System.Search;
with Ada.Directories;
with Files.Filter_Terms;
with Files.Model.Filtering;
with Files_Suite.Listings;
separate (Files_Suite.Model)
   procedure Test_Filter_Terms (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Filter_Terms.Item_Type;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Labelled : Files.Settings.Settings_Model := Settings;
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Terms    : constant Files.Filter_Terms.Terms := Files.Filter_Terms.Parse ("old  size>10M notes type:image");

      function Matches (Filter : String; Name : String) return Boolean is
        (Files.Filter_Terms.Matches_Name (Files.Filter_Terms.Parse (Filter), Name));

      function In_Folder (Filter : String; Path : String) return Boolean is
        (Files.Filter_Terms.Passes_Place (Files.Filter_Terms.Parse (Filter), Path));

      --  Whether an item changed at noon of a day passes.
      function Changed
        (Filter : String;
         Year   : Ada.Calendar.Year_Number;
         Month  : Ada.Calendar.Month_Number;
         Day    : Ada.Calendar.Day_Number)
         return Boolean
      is
         Noon : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (Year, Month, Day, 43_200.0);
      begin
         return Files.Filter_Terms.Passes
           (Files.Filter_Terms.Parse (Filter), Files.Filter_Terms.File_Type, True, 1, True, Noon, Noon);
      end Changed;

      function Shown (Filter : String) return Natural is
      begin
         Files.Model.Filtering.Set_Filter (Model, Filter);
         return Files.Model.Visible_Count (Model);
      end Shown;
   begin
      Assert (Natural (Terms.Words.Length) = 2 and then To_String (Terms.Words (2).Text) = "notes",
              "the words that are no terms are looked for");
      Assert (Terms.Min_Size = 10 * 1024 * 1024 and then Terms.Max_Size = -1, "size>10M is a lower bound");
      Assert (Terms.Of_Type = Files.Filter_Terms.Image_Type, "type:image asks for images");
      Assert (To_String (Files.Filter_Terms.Parse ("size>lots").Words (1).Text) = "size>lots",
              "a term that does not read is looked for");

      --  Words, phrases, exclusions, wildcards and expressions in names.
      Assert (Matches ("test bild", "Bild_Test.png"), "words match in any order and case");
      Assert (not Matches ("test bild", "test.png"), "every word is needed");
      Assert (not Matches ("""test bild""", "bild test.png"), "a phrase keeps its order");
      Assert (Matches ("""test bild""", "a Test Bild.png"), "a phrase is found as it is");
      Assert (not Matches ("test -old", "test old.png") and then Matches ("test -old", "test.png"),
              "-word leaves out what has it");
      Assert (Matches ("*.pdf", "Brief.PDF") and then not Matches ("*.pdf", "brief.pdf.txt"),
              "a wildcard stands for the whole name");
      Assert (Matches ("bild?.png", "bild" & Character'Val (16#C3#) & Character'Val (16#A9#) & ".png")
              and then not Matches ("bild?.png", "bild10.png"), "? is one character");
      Assert (Matches ("regex:^img_\d+\.", "IMG_0042.jpg")
              and then not Matches ("regex:^img_\d+\.", "my img_1.jpg"),
              "an expression is matched as one, whatever the case");
      Assert (Files.Filter_Terms.Parse ("regex:(").Bad_Pattern and then not Matches ("regex:(", "("),
              "an expression that does not read matches nothing");

      --  Folders, labels and days.
      Assert (In_Folder ("in:Dokumente", "/home/me/Dokumente/a/b.txt")
              and then not In_Folder ("in:Dokumente", "/home/me/Dokumente")
              and then not In_Folder ("in:Dokumente", "/home/me/Dokumente2/b.txt"),
              "in: a name is a folder the item lies in");
      Assert (In_Folder ("in:/home/me", "/home/me/x") and then not In_Folder ("in:/home/me", "/home/men/x"),
              "in: a path is that folder");
      Assert (To_String (Files.Filter_Terms.Parse ("label:rot").Label) = "rot", "label: keeps its word");
      Assert (Changed ("modified:2026-12", 2026, 12, 31) and then not Changed ("modified:2026-12", 2027, 1, 1)
              and then not Changed ("modified:2026-12", 2026, 11, 30), "modified: a month is all its days");
      Assert (Changed ("modified:2026-12-01..2026-12-24", 2026, 12, 24)
              and then not Changed ("modified:2026-12-01..2026-12-24", 2026, 12, 25),
              "a span holds both its days");

      --  The search bar's choices beside what is typed.
      Assert (Files.Filter_Terms.Composed ((others => <>), "a b", "/home/me") = "a b", "no choice adds nothing");
      Assert (Files.Filter_Terms.Composed
                ((Kind => Files.Filter_Terms.Image_Type, Size => Files.Filter_Terms.Over_1_MB, others => <>),
                 "size<5k a", "/home/me") = "type:image size<5k a",
              "what is typed counts over what is chosen");
      Assert (To_String (Files.Filter_Terms.Parse
                (Files.Filter_Terms.Composed
                    ((Place => Files.Filter_Terms.Home_Folder, others => <>), "a", "/home/a b"))
                .Root) = "/home/a b", "the home folder is where a search starts, its spaces kept");
      Assert (Files.Filter_Terms.Composed ((Pattern => True, others => <>), "a b", "") = "regex:a b",
              "what is typed is an expression when chosen");

      --  Contents: every word, anywhere in the text.
      declare
         package Contents renames Files.Filter_Terms.Contents;
         State : Contents.Scan := Contents.Start (Files.Filter_Terms.Parse ("one three"));
      begin
         Contents.Add (State, "first" & ASCII.LF & "a Three here" & ASCII.LF);
         Assert (not Contents.Is_Decided (State) and then not Contents.Matches (State), "one of two words is no match");
         Contents.Add (State, "one" & ASCII.LF);
         Assert (Contents.Is_Decided (State) and then Contents.Matches (State),
                 "words may be on any lines of a text, and in any of its pieces");
         Assert (Contents.Place_Of (State).Number = 2 and then To_String (Contents.Place_Of (State).Match) = "Three",
                 "the first place is the line of the first word found, as the text has it");
         State := Contents.Start (Files.Filter_Terms.Parse ("one -four"));
         Contents.Add (State, "one" & ASCII.LF);
         Assert (not Contents.Is_Decided (State), "an excluded word may still come");
         Contents.Add (State, "four" & ASCII.LF);
         Assert (Contents.Is_Decided (State) and then not Contents.Matches (State), "and then rules the text out");
      end;
      Assert (not Files.Filter_Terms.Has_Terms (Files.Filter_Terms.Parse ("plain name")), "a name has no terms");

      Reset_Root;
      Write_Filler_File (Join (Root, "big.bin"), 'x', 4096);
      Write_File (Join (Root, "small.txt"), "abc");
      Write_File (Join (Root, "photo.png"), "not really");
      Ada.Directories.Create_Path (Join (Root, "sub"));
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);

      Files_Suite.Support.Assert_Equal (Shown ("size>1k"), 1, "size>1k keeps the one large file");
      Files_Suite.Support.Assert_Equal (Shown ("size<1k"), 2, "size<1k keeps the small files, not the folder");
      Files_Suite.Support.Assert_Equal (Shown ("type:folder"), 1, "type:folder keeps the folder");
      Files_Suite.Support.Assert_Equal (Shown ("type:image"), 1, "type:image keeps the picture");
      Files_Suite.Support.Assert_Equal (Shown ("type:file"), 3, "type:file keeps every file");
      Files_Suite.Support.Assert_Equal (Shown ("small size<1k"), 1, "a name and a term both apply");
      Files_Suite.Support.Assert_Equal (Shown ("modified<1d"), 4, "everything was changed today");
      Files_Suite.Support.Assert_Equal (Shown ("modified>1d"), 0, "nothing is older than a day");
      Files_Suite.Support.Assert_Equal (Shown (""), 4, "no filter shows everything");

      --  A label, as the controller hands the settings' to the model.
      Files.Settings.Path_References.Testing.Set_Label
        (Labelled, Join (Root, "small.txt"), Files.Preference_Types.Red);
      Files.Model.Filtering.Set_Filter (Model, "label:red");
      Files.Controller.Sync_Grouping (Model, Labelled);
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 1, "label:red keeps what is labelled red");
      Files.Model.Filtering.Set_Filter (Model, "label:nonsense");
      Files.Controller.Sync_Grouping (Model, Labelled);
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 0, "no item has a label there is not");
      Files.Model.Filtering.Set_Filter (Model, "");

      --  A choice narrows what is shown, and clearing the filter ends it.
      Files.Model.Filtering.Choose (Model, (Kind => Files.Filter_Terms.Image_Type, others => <>));
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 1, "a chosen type narrows the folder");
      Files.Model.Filtering.Clear_Filter (Model);
      Files_Suite.Support.Assert_Equal (Files.Model.Visible_Count (Model), 4, "clearing takes the choices back");

      Write_File (Join (Root, "sub/deep.png"), "p");
      Files_Suite.Support.Assert_Equal
        (Natural (Files_Suite.Listings.Search_Names (Root, "in:. type:image", Settings).Items.Length), 1,
         "in:. keeps a search out of the subfolders");
      Files_Suite.Support.Assert_Equal
        (Natural (Files_Suite.Listings.Search_Names
           (Root, "in:""" & Join (Root, "sub") & """ png", Settings).Items.Length), 1,
         "a search starts where in: says");
      Files_Suite.Support.Assert_Equal
        (Natural
           (Files.Refresh.Testing.Search_View
              (Root, "label:red", Files.UI_Types.Search_Names, Labelled).Items.Length), 1,
         "a search finds what has a label");

      declare
         Search : constant Files.File_System.Search.Recursive_Search_Result :=
           Files_Suite.Listings.Search_Names (Root, "photo type:image", Settings);
      begin
         Files_Suite.Support.Assert_Equal (Natural (Search.Items.Length), 1, "a search applies the terms too");
      end;
   end Test_Filter_Terms;

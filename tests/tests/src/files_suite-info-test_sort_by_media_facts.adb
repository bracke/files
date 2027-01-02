with Files.Application.Window_Polls;
with Ada.Calendar;
with Files.Media_Facts;
with Files.Model.Media_Details;
with Files.Model.Selection;
with Files.Preference_Types;
with Files_Suite.Support.Models;
separate (Files_Suite.Info)
   --  The list is ordered by length, artist and dimensions as they are read,
   --  whatever columns are shown; a file without one comes last either way,
   --  and the selection stays with its item.
   procedure Test_Sort_By_Media_Facts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Earlier  : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2020, 5, 1);
      Later    : constant Ada.Calendar.Time := Ada.Calendar.Time_Of (2021, 5, 1);
      package Media renames Files.Model.Media_Details;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;

      --  The names shown, in order, each followed by a blank.
      function Order return String is
         Names : Unbounded_String;
      begin
         for Row of Files.Model.Visible_Rows (Model) loop
            Append (Names, To_String (Row.Item.Name) & " ");
         end loop;
         return To_String (Names);
      end Order;

      procedure Expect (Field : Files.Types.Sort_Field; Ascending : Boolean; Names : String) is
      begin
         Files.Model.Apply_Sort (Model, Field, Ascending);
         Files_Suite.Support.Assert_Equal (Order, Names, Field'Image & " " & Ascending'Image);
      end Expect;

      --  Answer the files asked for, as the reader would.
      procedure Answer is
         Found : Files.Media_Facts.Answer_Vectors.Vector;
      begin
         for Target of Media.Batch (Model) loop
            declare
               Name : constant String := Ada.Directories.Simple_Name (To_String (Target.Path));
            begin
               Found.Append
                 (Files.Media_Facts.Answer'
                    (Path   => Target.Path,
                     Listed => Target.Listed,
                     Found  =>
                       (if Name = "a.mp3"
                        then (Milliseconds => 9_000, Artist => To_Unbounded_String ("zoe"), others => <>)
                        elsif Name = "b.mp3"
                        then (Milliseconds => 300, Artist => To_Unbounded_String ("Anna"), others => <>)
                        elsif Name = "c.png" then (Width => 40, Height => 30, Taken => Later, others => <>)
                        elsif Name = "d.png" then (Width => 100, Height => 2, Taken => Earlier, others => <>)
                        else (others => <>))));
            end;
         end loop;
         Media.Note (Model, Found);
      end Answer;
   begin
      Reset_Root;
      for Name of Files.Types.String_Vectors.Vector'
        [To_Unbounded_String ("a.mp3"), To_Unbounded_String ("b.mp3"), To_Unbounded_String ("c.png"),
         To_Unbounded_String ("d.png"), To_Unbounded_String ("e.txt")]
      loop
         Write_Binary_File (Join (Root, To_String (Name)), "x");
      end loop;
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
      Assert (Files.Model.Selection.Select_By_Path (Model, Join (Root, "a.mp3")), "a song is selected");

      Expect (Files.Types.Sort_Length, True, "a.mp3 b.mp3 c.png d.png e.txt ");
      Files.Application.Window_Polls.Poll_Media_Details (Model, Settings.Column_Visible, 135);
      Files_Suite.Support.Assert_Equal
        (Natural (Media.Batch (Model).Length), 4, "what is sorted by is read, though no such column is shown");
      Answer;
      Files_Suite.Support.Assert_Equal (Order, "b.mp3 a.mp3 c.png d.png e.txt ", "the order follows what is read");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Name (Model), "a.mp3", "the selection stays with its item");
      Expect (Files.Types.Sort_Length, False, "a.mp3 b.mp3 c.png d.png e.txt ");
      Expect (Files.Types.Sort_Artist, True, "b.mp3 a.mp3 c.png d.png e.txt ");
      Expect (Files.Types.Sort_Artist, False, "a.mp3 b.mp3 c.png d.png e.txt ");
      Expect (Files.Types.Sort_Dimensions, True, "d.png c.png a.mp3 b.mp3 e.txt ");
      Expect (Files.Types.Sort_Dimensions, False, "c.png d.png a.mp3 b.mp3 e.txt ");
      Expect (Files.Types.Sort_Taken, True, "d.png c.png a.mp3 b.mp3 e.txt ");
      Expect (Files.Types.Sort_Taken, False, "c.png d.png a.mp3 b.mp3 e.txt ");
   end Test_Sort_By_Media_Facts;

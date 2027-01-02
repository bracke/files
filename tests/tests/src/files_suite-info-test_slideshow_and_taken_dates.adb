with Ada.Calendar;
with Ada.Real_Time;
with Ada.Streams;
with Files.Controller;
with Files.Images.Taken_Dates.Testing;
with Files.Input_Actions;
with Files.Model.Quick_Look;
with Files.Model.Selection;
with Files_Suite.Support.Models;
separate (Files_Suite.Info)
   --  A slideshow begins with the folder's first picture, goes on to the next
   --  when that had its time, passes over what is no picture, starts again
   --  after the last, and ends as it is stopped or closed. When a photo was
   --  taken is read from either byte order, and a broken block says nothing.
   procedure Test_Slideshow_And_Taken_Dates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Ada.Real_Time.Time;
      use type Ada.Streams.Stream_Element_Array;
      use type Ada.Streams.Stream_Element_Offset;
      package Preview renames Files.Model.Quick_Look;
      subtype Bytes is Ada.Streams.Stream_Element_Array;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Result   : Files.Interaction.Interaction_Result;
      Soon     : Ada.Real_Time.Time;

      --  A 1 by 1 picture.
      Picture  : constant String := "P6" & ASCII.LF & "1 1" & ASCII.LF & "255" & ASCII.LF & "abc";

      procedure Press (Key : Guikit.Input.Key_Code) is
      begin
         Files.Interaction.Handle_Key (Model, Settings, "", Key, Result => Result);
      end Press;

      procedure Expect (Name, What : String) is
      begin
         Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Name (Model), Name, What);
      end Expect;

      function Text_Of (Value : String) return Bytes is
         Result : Bytes (1 .. Value'Length);
      begin
         for Index in Value'Range loop
            Result (Ada.Streams.Stream_Element_Offset (Index - Value'First) + 1) := Character'Pos (Value (Index));
         end loop;
         return Result;
      end Text_Of;

      --  A block whose details stand at 26 and whose date at 44.
      function Block (Big : Boolean; Date : String) return Bytes is
        (if Big
         then Text_Of ("MM") & [0, 42, 0, 0, 0, 8,
                                0, 1, 16#87#, 16#69#, 0, 4, 0, 0, 0, 1, 0, 0, 0, 26, 0, 0, 0, 0,
                                0, 1, 16#90#, 3, 0, 2, 0, 0, 0, 20, 0, 0, 0, 44, 0, 0, 0, 0]
              & Text_Of (Date) & [1 => 0]
         else Text_Of ("II") & [42, 0, 8, 0, 0, 0,
                                1, 0, 16#69#, 16#87#, 4, 0, 1, 0, 0, 0, 26, 0, 0, 0, 0, 0, 0, 0,
                                1, 0, 3, 16#90#, 2, 0, 20, 0, 0, 0, 44, 0, 0, 0, 0, 0, 0, 0]
              & Text_Of (Date) & [1 => 0]);

      Date     : constant String := "2024:07:09 21:30:05";
      Expected : constant Ada.Calendar.Time :=
        Ada.Calendar.Time_Of (2024, 7, 9, Duration (21 * 3_600 + 30 * 60 + 5));
      Head     : constant Bytes := [16#FF#, 16#D8#, 16#FF#, 16#E1#, 0, 72];
   begin
      for Big in Boolean loop
         Assert (Files.Images.Taken_Dates.Testing.Taken_In (Block (Big, Date)) = Expected,
                 "a raw photo's date is read, big end first: " & Big'Image);
         Assert
           (Files.Images.Taken_Dates.Testing.Taken_In (Head & Text_Of ("Exif") & [0, 0] & Block (Big, Date)) = Expected,
            "a JPEG's date is read, big end first: " & Big'Image);
      end loop;
      Assert (Files.Images.Taken_Dates.Testing.Taken_In (Block (True, "0000:00:00 00:00:00"))
              = Files.Types.Unknown_Time, "a clock never set says nothing");
      for Last in Ada.Streams.Stream_Element_Offset range 0 .. 62 loop
         Assert
           (Files.Images.Taken_Dates.Testing.Taken_In (Block (True, Date) (1 .. Last)) = Files.Types.Unknown_Time,
            "a block cut short says nothing:" & Last'Image);
      end loop;

      Reset_Root;
      Write_Binary_File (Join (Root, "a.txt"), "text");
      Write_Binary_File (Join (Root, "b.ppm"), Picture);
      Write_Binary_File (Join (Root, "c.txt"), "text");
      Write_Binary_File (Join (Root, "d.ppm"), Picture);
      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
      Files.Interaction.Apply_Input_Action
        (Model, Settings, "",
         (Kind    => Files.Input_Actions.Command_Input_Action,
          Command => Files.Commands.Toggle_Slideshow_Command),
         Guikit.Input.No_Modifiers, Result);
      Assert (Preview.In_Slideshow (Model) and then Files.Model.Full_Screen (Model),
              "the slideshow fills the screen");
      Expect ("b.ppm", "it begins with the first picture");
      Soon := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (60);
      Files.Controller.Advance_Slideshow (Model, Ada.Real_Time.Clock);
      Expect ("b.ppm", "a picture has its time");
      Files.Controller.Advance_Slideshow (Model, Soon);
      Expect ("d.ppm", "what is no picture is passed over");
      Files.Controller.Advance_Slideshow (Model, Soon);
      Expect ("b.ppm", "after the last comes the first");
      Press (Guikit.Input.Key_S);
      Files.Controller.Advance_Slideshow (Model, Soon);
      Expect ("b.ppm", "S stops it");
      Press (Guikit.Input.Key_S);
      Assert (Preview.In_Slideshow (Model), "and S starts it again");
      Preview.Close (Model);
      Preview.Open (Model, (others => <>));
      Assert (not Preview.In_Slideshow (Model), "closing the preview ends it");
      Reset_Root;
   end Test_Slideshow_And_Taken_Dates;

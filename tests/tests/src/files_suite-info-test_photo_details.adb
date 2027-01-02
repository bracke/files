with Ada.Streams;
with Files.Events;
with Files.Extra_Info;
with Files.File_System;
with Files.Images.Photo_Details.Testing;
with Files.Input_Actions;
with Files.Model.Handover;
with Files.Model.Info_Pane;
with Files.Rendering.Testing;
separate (Files_Suite.Info)
   --  A photo's camera, lens, exposure and place are read from either byte
   --  order and said as cameras and maps do; cut short anywhere, a block
   --  raises nothing. A raw photo's reach the item's details.
   procedure Test_Photo_Details (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Ada.Streams.Stream_Element_Offset;
      use type Files.Extra_Info.Photo_Info;
      package Labels renames Files.Rendering.Testing;

      --  A block of a photo taken in Sydney.
      function Block (Big : Boolean) return String is
         Result : Unbounded_String := To_Unbounded_String (if Big then "MM" else "II");

         function Number (Value : Natural; Count : Positive) return String is
            Bytes : String (1 .. Count);
            Rest  : Natural := Value;
         begin
            for Index in 1 .. Count loop
               Bytes (if Big then Count + 1 - Index else Index) := Character'Val (Rest mod 256);
               Rest := Rest / 256;
            end loop;
            return Bytes;
         end Number;

         --  An entry whose value is a place or a number.
         procedure Add (Tag, Of_Type, Count, Value : Natural) is
         begin
            Append
              (Result,
               Number (Tag, 2) & Number (Of_Type, 2) & Number (Count, 4)
               & (if Of_Type = 3 then Number (Value, 2) & ASCII.NUL & ASCII.NUL else Number (Value, 4)));
         end Add;

         procedure Add_Letter (Tag : Natural; Letter : Character) is
         begin
            Append
              (Result,
               Number (Tag, 2) & Number (2, 2) & Number (2, 4) & Letter & ASCII.NUL & ASCII.NUL & ASCII.NUL);
         end Add_Letter;

         procedure Add_Fraction (Top, Bottom : Natural) is
         begin
            Append (Result, Number (Top, 4) & Number (Bottom, 4));
         end Add_Fraction;
      begin
         Append (Result, Number (42, 2) & Number (8, 4));
         Append (Result, Number (4, 2));
         Add (16#010F#, 2, 6, 182);
         Add (16#0110#, 2, 13, 188);
         Add (16#8769#, 4, 1, 62);
         Add (16#8825#, 4, 1, 128);
         Append (Result, Number (0, 4));
         Append (Result, Number (5, 2));
         Add (16#829A#, 5, 1, 202);
         Add (16#829D#, 5, 1, 210);
         Add (16#8827#, 3, 1, 400);
         Add (16#920A#, 5, 1, 218);
         Add (16#A434#, 2, 13, 226);
         Append (Result, Number (0, 4));
         Append (Result, Number (4, 2));
         Add_Letter (1, 'S');
         Add (2, 5, 3, 240);
         Add_Letter (3, 'E');
         Add (4, 5, 3, 264);
         Append (Result, Number (0, 4));
         Append (Result, "Canon" & ASCII.NUL & "Canon EOS R5" & ASCII.NUL & ASCII.NUL);
         Add_Fraction (1, 250);
         Add_Fraction (28, 10);
         Add_Fraction (50, 1);
         Append (Result, "RF50mm F1.2L" & ASCII.NUL & ASCII.NUL);
         Add_Fraction (33, 1);
         Add_Fraction (51, 1);
         Add_Fraction (2_448, 100);
         Add_Fraction (151, 1);
         Add_Fraction (12, 1);
         Add_Fraction (5_508, 100);
         return To_String (Result);
      end Block;

      function Photo_In (Text : String) return Files.Extra_Info.Photo_Info is
         Data : Ada.Streams.Stream_Element_Array (1 .. Text'Length);
      begin
         for Index in Text'Range loop
            Data (Ada.Streams.Stream_Element_Offset (Index - Text'First) + 1) := Character'Pos (Text (Index));
         end loop;
         return Files.Images.Photo_Details.Testing.Details_In (Data).Photo;
      end Photo_In;

      procedure Expect_Exposure (Photo : Files.Extra_Info.Photo_Info; Expected : String) is
      begin
         Files_Suite.Support.Assert_Equal (Labels.Exposure_Text (Photo), Expected, "how it was taken");
      end Expect_Exposure;
   begin
      for Big in Boolean loop
         declare
            Photo : constant Files.Extra_Info.Photo_Info := Photo_In (Block (Big));
         begin
            Files_Suite.Support.Assert_Equal
              (To_String (Photo.Camera), "Canon EOS R5", "the maker is not said twice");
            Files_Suite.Support.Assert_Equal (To_String (Photo.Lens), "RF50mm F1.2L", "the lens");
            Expect_Exposure (Photo, "1/250 s, f/2.8, ISO 400, 50 mm");
            Files_Suite.Support.Assert_Equal
              (Labels.Location_Text (Photo), "-33.85680, 151.21530", "where it was taken");
            Files_Suite.Support.Assert_Equal
              (Files.Extra_Info.Map_Address (Photo),
               "https://www.openstreetmap.org/?mlat=-33.85680&mlon=151.21530#map=16/-33.85680/151.21530",
               "where a map shows it");
            for Last in 1 .. Block (Big)'Length loop
               Assert (Photo_In (Block (Big) (1 .. Last)).Exposure in 0 | 4_000, "cut short, it says that or nothing");
            end loop;
         end;
      end loop;
      Expect_Exposure ((Exposure => 2_500_000, others => <>), "2.5 s");
      Expect_Exposure ((Exposure => 333_333, Aperture => 95, others => <>), "1/3 s, f/0.95");
      Expect_Exposure ((Focal_Length => 42, Sensitivity => 12_800, others => <>), "ISO 12800, 4.2 mm");
      Expect_Exposure ((others => <>), "");
      Files_Suite.Support.Assert_Equal (Labels.Location_Text ((others => <>)), "", "no place, no words");
      Files_Suite.Support.Assert_Equal (Files.Extra_Info.Map_Address ((others => <>)), "", "and no map");

      Reset_Root;
      Write_Binary_File (Join (Root, "a.cr2"), Block (True));
      Write_Binary_File (Join (Root, "b.png"), "no picture");
      Assert
        (Files.File_System.Extra_Info_Of
           (Join (Root, "a.cr2"), Files.Types.Regular_File_Item, "image/x-canon-cr2").Photo = Photo_In (Block (True)),
         "a raw photo's details are the item's");
      --  In the info pane the place is pressed for the map.
      declare
         LH    : constant Positive := 20;
         Model : Files.Model.Window_Model;
      begin
         Files_Suite.Support.Models.Open_Folder (Model, Root, Files.Settings.Default_Settings);
         Files_Suite.Support.Models.Select_Name (Model, "a.cr2");
         Files.Model.Handover.Set_Host_Offers (Model, (others => True));
         Files.Model.Info_Pane.Toggle_Info_Pane (Model);
         Files.Model.Info_Pane.Set_Selected_Item_Extra
           (Model, Files.File_System.Extra_Info_Of
                     (Join (Root, "a.cr2"), Files.Types.Regular_File_Item, "image/x-canon-cr2"));
         declare
            Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
            Frame : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands (Snap, 900, 1_200, LH);
            Place : Files.Rendering.Click_Region renames Frame.Place_Hit;
            Click : constant Files.Input_Actions.Input_Action :=
              Files.Events.Translate_Click
                (Snapshot => Snap, Frame => Frame, X => Place.X + 2, Y => Place.Y + 2,
                 Width => 900, Height => 1_200, Line_Height => LH);
         begin
            Assert (Place.Width > 0, "the place is there to press");
            Assert (Click.Kind in Files.Input_Actions.Command_Input_Action
                    and then Click.Command in Files.Commands.Show_On_Map_Command, "and asks for the map");
         end;
      end;
      Assert
        (Files.File_System.Extra_Info_Of
           (Join (Root, "b.png"), Files.Types.Regular_File_Item, "image/png").Photo = (others => <>),
         "what is no photo has none");
      Reset_Root;
   end Test_Photo_Details;

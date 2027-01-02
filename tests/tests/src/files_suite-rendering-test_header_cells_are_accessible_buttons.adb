with Files.Preference_Types;
with Files.Rendering.Hit;
separate (Files_Suite.Rendering)
   --  Each sortable details-header cell is a button of its own for screen
   --  readers, named for its column, placed so its centre hits that cell, and
   --  carrying that column's sort command -- what activating it from a screen
   --  reader dispatches. Every visible sortable column has one.
   procedure Test_Header_Cells_Are_Accessible_Buttons (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files.Preference_Types;
      Snap    : constant View_Snapshot := Sample_Snapshot (6, Files.Preference_Types.Details);
      Layout  : constant Guikit.Draw.Layout_Metrics := Calculate_Layout (Snap, 900, 480, 20);
      Frame   : constant Frame_Commands := Build_Frame_Commands (Snap, 900, 480, 20);

      --  What each sortable column is named and sorts by, written out here
      --  rather than read from the table the hit test reads.
      type Expectation is record
         Label_Key : Unbounded_String;
         Field     : Files.Types.Sort_Field;
         Sortable  : Boolean;
      end record;
      Expected : constant array (Detail_Column) of Expectation :=
        [Name_Column        => (To_Unbounded_String ("details.name"), Files.Types.Sort_Name, True),
         Modified_Column    => (To_Unbounded_String ("details.modified"), Files.Types.Sort_Changed, True),
         Size_Column        => (To_Unbounded_String ("details.size"), Files.Types.Sort_Size, True),
         Filetype_Column    => (To_Unbounded_String ("details.filetype"), Files.Types.Sort_Type, True),
         Created_Column     => (To_Unbounded_String ("details.created"), Files.Types.Sort_Created, True),
         Permissions_Column => (To_Unbounded_String ("details.permissions"), Files.Types.Sort_Name, False),
         Dimensions_Column  => (To_Unbounded_String ("details.dimensions"), Files.Types.Sort_Dimensions, True),
         Length_Column      => (To_Unbounded_String ("details.length"), Files.Types.Sort_Length, True),
         Artist_Column      => (To_Unbounded_String ("details.artist"), Files.Types.Sort_Artist, True),
         Taken_Column       => (To_Unbounded_String ("details.taken"), Files.Types.Sort_Taken, True)];
      Seen : array (Detail_Column) of Natural := [others => 0];

      function Starts_With (Text, Head : String) return Boolean is
        (Text'Length >= Head'Length and then Text (Text'First .. Text'First + Head'Length - 1) = Head);
   begin
      for Node of Frame.Accessibility loop
         if Node.Role = Guikit.Draw.Role_Button then
            declare
               Name : constant String := To_String (Node.Name);
               Cell : constant Detail_Header_Cell :=
                 Files.Rendering.Hit.Details_Header_Cell_At
                   (Snap, Layout, Node.X + Node.Width / 2, Node.Y + Node.Height / 2, 20);
            begin
               if Cell.Present then
                  Seen (Cell.Column) := Seen (Cell.Column) + 1;
                  Assert (Expected (Cell.Column).Sortable, Name & " is a button only on a sortable column");
                  Assert (Starts_With (Name, Files.Localization.Text (To_String (Expected (Cell.Column).Label_Key))),
                          Name & " is named for the column its centre hits, " & Cell.Column'Image);
                  Assert (Cell.Command = Files.Commands.Sort_Command (Expected (Cell.Column).Field),
                          Name & " sorts by its own column's field when activated");
               end if;
            end;
         end if;
      end loop;
      for Column in Detail_Column loop
         if Snap.Detail_Columns_Visible (Column) and then Expected (Column).Sortable then
            Files_Suite.Support.Assert_Equal
              (Seen (Column), 1, "the visible sortable column " & Column'Image & " has one button");
         else
            Files_Suite.Support.Assert_Equal
              (Seen (Column), 0, "the column " & Column'Image & " has no button");
         end if;
      end loop;
      Assert ((for some Column in Detail_Column => Seen (Column) > 0), "some header cell is a button");
   end Test_Header_Cells_Are_Accessible_Buttons;

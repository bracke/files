with Files.Model.Info_Pane;
with Files_Suite.Listings;
with Files.Rendering.Testing;
with Files.Rendering.Layouts;
separate (Files_Suite.Info)
   procedure Test_Info_Pane_Coalesced_Multi (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Load     : Files.File_System.Directory_Load_Result;
      Snapshot : Files.Rendering.View_Snapshot;
      Frame    : Files.Rendering.Frame_Commands;
   begin
      Reset_Root;
      Write_File (Join (Root, "alpha.txt"), "aaaa");
      Write_File (Join (Root, "beta.txt"), "bbbb");
      Load := Files_Suite.Listings.Load_Directory (Root, Settings);
      Files.Model.Initialize (Model, Root, Load.Items, Root);
      Files.Model.Selection.Select_All_Visible (Model);
      Files.Model.Info_Pane.Toggle_Info_Pane (Model);
      Files_Suite.Support.Assert_Equal (Files.Model.Selection.Selected_Count (Model), 2, "two items are selected");

      Snapshot := Files.Rendering.Testing.Build_Snapshot (Model);
      --  Wide enough that a short permissions line ("readable, writable") does
      --  not wrap, so the coalesced one-row-per-item layout is what is tested.
      Frame := Files.Rendering.Build_Frame_Commands (Snapshot, Width => 1600, Height => 1200, Line_Height => 20);

      declare
         Layout      : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snapshot, Width => 1600, Height => 1200, Line_Height => 20);
         Info_Layout : constant Files.Rendering.Layouts.Info_Pane_Layout :=
           Files.Rendering.Layouts.Calculate_Info_Pane_Layout (Snapshot, Layout, Line_Height => 20);

         --  Count the distinct rows a label appears on within the info pane
         --  (the label is drawn twice per row for a faux-bold weight).
         function Rows_Showing (Label : String) return Natural is
            Rows  : Natural := 0;
            Last  : Integer := -1;
         begin
            for Text of Frame.Text loop
               if Text.X >= Info_Layout.X
                 and then To_String (Text.Text) = Label
                 and then Integer (Text.Y) /= Last
               then
                  Rows := Rows + 1;
                  Last := Integer (Text.Y);
               end if;
            end loop;
            return Rows;
         end Rows_Showing;

         --  The rows the catalog's Key labels.
         function Label_Rows (Key : String) return Natural is (Rows_Showing (Files.Localization.Text (Key)));

         function Value_Present (Value : String) return Boolean is
         begin
            for Text of Frame.Text loop
               if Text.X >= Info_Layout.X and then To_String (Text.Text) = Value then
                  return True;
               end if;
            end loop;
            return False;
         end Value_Present;

         --  Some info-pane text row ends with the given " (<name>)" postfix.
         function Value_Ends_With (Postfix : String) return Boolean is
         begin
            for Text of Frame.Text loop
               if Text.X >= Info_Layout.X
                 and then Length (Text.Text) >= Postfix'Length
                 and then Slice (Text.Text, Length (Text.Text) - Postfix'Length + 1, Length (Text.Text)) = Postfix
               then
                  return True;
               end if;
            end loop;
            return False;
         end Value_Ends_With;

         --  Some info-pane text row contains both substrings.
         function Row_Has_Both (A : String; B : String) return Boolean is
         begin
            for Text of Frame.Text loop
               if Text.X >= Info_Layout.X
                 and then Ada.Strings.Fixed.Index (To_String (Text.Text), A) > 0
                 and then Ada.Strings.Fixed.Index (To_String (Text.Text), B) > 0
               then
                  return True;
               end if;
            end loop;
            return False;
         end Row_Has_Both;
      begin
         Files_Suite.Support.Assert_Equal (Rows_Showing ("Name"), 0, "there is no dedicated Name section");
         Assert (not Value_Present ("alpha.txt") and then not Value_Present ("beta.txt"),
                 "item names appear only as postfixes, not as bare Name rows");
         Files_Suite.Support.Assert_Equal (Label_Rows ("info.size"), 1, "Size label appears once");
         Files_Suite.Support.Assert_Equal (Label_Rows ("info.filetype"), 1, "Filetype label appears once");
         Files_Suite.Support.Assert_Equal (Label_Rows ("info.modified"), 1, "Modified label appears once");
         Files_Suite.Support.Assert_Equal (Rows_Showing ("Kind"), 0, "the redundant Kind section is removed");
         Assert (Row_Has_Both (Files.Localization.Text ("info.permissions.readable"),
                               Files.Localization.Text ("info.permissions.writable")),
                 "an item's readable and writable permissions share one coalesced row");
         Assert (Value_Ends_With (" (alpha.txt)") and then Value_Ends_With (" (beta.txt)"),
                 "every section row is postfixed with its item name");

         --  No leftover header gap: the first section starts at the pane top.
         declare
            Filetype_Label : constant String := Files.Localization.Text ("info.filetype");
            Top_Y          : Integer := Integer'Last;
         begin
            for Text of Frame.Text loop
               if Text.X >= Info_Layout.X
                 and then To_String (Text.Text) = Filetype_Label
                 and then Integer (Text.Y) < Top_Y
               then
                  Top_Y := Integer (Text.Y);
               end if;
            end loop;
            Files_Suite.Support.Assert_Equal
              (Top_Y,
               Info_Layout.Y + 10,
               "the first info-pane section starts at the pane top with no reserved header gap");
         end;
      end;
   end Test_Info_Pane_Coalesced_Multi;

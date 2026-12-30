with Files.Model.Search_Bar;
with Files.Search_Bar;
with Files.Rendering.Testing;
with Files.Input_Actions;
with Files.Model.Command_Palette;
with Files.Model.Context_Menu;
with Files.Model.Label_Picker;
with Files.Model.Printing;
with Files.Model.Quick_Look;
with Files.Model.Root_Selector;
with Files.Model.Sort_Menu;
with Files.Model.Tree_Panel;
with Files.Overlays.Regexp_Helper;
with Files.Overlays.Settings_Form;
with Files.Quick_Look;
with Files_Suite.Support.Models;
with Files_Suite.Support.Disk;
separate (Files_Suite.Interaction)
   --  Every pair of overlays open together answers as one stack,
   --  Files.UI_Types.Overlay_Stack: the one above is the model's topmost
   --  overlay and the pointer's (a click goes to it), Escape closes it and
   --  leaves the one below open, and the wheel scrolls no region of the one
   --  below. An overlay added with its place in the stack wrong fails here.
   procedure Test_Overlay_Stack_Pairs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.UI_Types.Input_Overlay;
      package UI renames Files.UI_Types;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;

      --  Where Overlay sits in the stack: 1 is on top.
      function Place (Overlay : UI.Input_Overlay) return Positive is
      begin
         for Index in UI.Overlay_Stack'Range loop
            if UI.Overlay_Stack (Index) = Overlay then
               return Index;
            end if;
         end loop;
         raise Program_Error with "an overlay outside the stack: " & Overlay'Image;
      end Place;

      --  A snapshot with Overlay's flag set, as a model with it open draws.
      procedure Show (Snap : in out Files.Rendering.View_Snapshot; Overlay : UI.Input_Overlay) is
      begin
         case Overlay is
            when UI.Settings_Pane_Overlay   => Snap.Settings_Pane_Open := True;
            when UI.Regexp_Helper_Overlay   => Snap.Regexp_Helper_Open := True;
            when UI.Command_Palette_Overlay => Snap.Command_Palette_Open := True;
            when UI.Root_Selector_Overlay   => Snap.Root_Selector_Open := True;
            when UI.Sort_Menu_Overlay       => Snap.Sort_Menu_Open := True;
            when UI.Search_Menu_Overlay     =>
               Snap.Search_Bar_Open := True;
               Snap.Search_Menu_Open := True;
            when UI.Context_Menu_Overlay    => Snap.Context_Menu_Open := True;
            when UI.Label_Picker_Overlay    => Snap.Label_Picker_Open := True;
            when UI.Quick_Look_Overlay      => Snap.Quick_Look.Open := True;
            when UI.Print_Dialog_Overlay    => Snap.Print_Dialog.Open := True;
            when UI.Tree_Pick_Overlay       => Snap.Tree_Pick_Active := True;
            when UI.Paste_Conflict_Overlay  => Snap.Paste_Conflict_Open := True;
            when UI.Foreground_Job_Overlay  => Snap.Paste_Progress.Open := True;
         end case;
      end Show;

      --  Whether Overlay is open, as the frame drawn next shows it.
      function Is_Open (Model : Files.Model.Window_Model; Overlay : UI.Input_Overlay) return Boolean is
        (Files.Rendering.Testing.Overlay_Open (Files.Rendering.Build_Snapshot (Model, Settings), Overlay));

      --  Open Overlay in Model as the window opens it; False for the two a
      --  job opens (a paste's conflict, a job's progress), which the
      --  snapshot pass covers.
      function Open (Model : in out Files.Model.Window_Model; Overlay : UI.Input_Overlay) return Boolean is
         Roots   : Files.Types.String_Vectors.Vector;
         Sources : Files.Types.String_Vectors.Vector;
      begin
         case Overlay is
            when UI.Settings_Pane_Overlay =>
               Files.Overlays.Settings_Form.Begin_Edit (Model, Settings);
            when UI.Regexp_Helper_Overlay =>
               Files.Overlays.Regexp_Helper.Open (Model, "", Is_Expression => False);
            when UI.Command_Palette_Overlay =>
               Files.Model.Command_Palette.Open (Model);
            when UI.Root_Selector_Overlay =>
               Roots.Append (Ada.Strings.Unbounded.To_Unbounded_String (Files_Suite.Support.Disk.Root));
               Files.Model.Root_Selector.Open (Model, Roots);
            when UI.Sort_Menu_Overlay =>
               if not Is_Open (Model, Overlay) then
                  Files.Model.Sort_Menu.Toggle (Model);
               end if;
            when UI.Search_Menu_Overlay =>
               if not Files.Model.Search_Bar.Is_Open (Model) then
                  Files.Model.Search_Bar.Toggle (Model);
               end if;
               Files.Model.Search_Bar.Open_Menu (Model, Files.Search_Bar.Type_Menu);
            when UI.Context_Menu_Overlay =>
               Files.Model.Context_Menu.Open (Model, 100, 100, UI.Context_Menu_Item);
            when UI.Label_Picker_Overlay =>
               Files.Model.Label_Picker.Open (Model);
            when UI.Quick_Look_Overlay =>
               Files.Model.Quick_Look.Open (Model, (Kind => Files.Quick_Look.Text_Content, others => <>));
            when UI.Print_Dialog_Overlay =>
               --  Over the preview it prints.
               if not Files.Model.Quick_Look.Is_Open (Model) then
                  Files.Model.Quick_Look.Open (Model, (Kind => Files.Quick_Look.Text_Content, others => <>));
               end if;
               Files.Model.Printing.Open (Model);
            when UI.Tree_Pick_Overlay =>
               Sources.Append
                 (Ada.Strings.Unbounded.To_Unbounded_String
                    (Files_Suite.Support.Disk.Join (Files_Suite.Support.Disk.Root, "Alpha.txt")));
               Files.Model.Tree_Panel.Begin_Pick
                 (Model, Files.Model.Pick_Copy, Sources, Files_Suite.Support.Disk.Root);
            when UI.Paste_Conflict_Overlay | UI.Foreground_Job_Overlay =>
               return False;
         end case;
         return True;
      end Open;

      Pairs_Open : Natural := 0;
   begin
      --  The pointer and the wheel, over every pair: the snapshot's flags.
      for Upper of UI.Overlay_Stack loop
         for Lower of UI.Overlay_Stack loop
            if Place (Upper) < Place (Lower) then
               declare
                  Model : constant Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
                  Snap  : Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
                  Pair  : constant String := Upper'Image & " over " & Lower'Image;
               begin
                  Show (Snap, Lower);
                  Show (Snap, Upper);
                  Files_Suite.Support.Assert_Equal
                    (Files.Rendering.Topmost_Overlay_Position (Snap), Place (Upper),
                     Pair & ": the pointer goes to the one above");
                  declare
                     Wheel : constant Files.Input_Actions.Input_Action :=
                       Files.Events.Translate_Scroll_At
                         (Snap, Target_W / 2, Target_H / 2, Target_W, Target_H, Y_Offset => 1, Line_Height => Line);
                     Below : constant Files.Input_Actions.Scroll_Target :=
                       Files.Input_Actions.Overlay_Scroll_Target (Lower);
                  begin
                     Assert (Wheel.Kind /= Files.Input_Actions.Scroll_Input_Action
                             or else Below = Files.Input_Actions.Overlay_Scroll_Target (Upper)
                             or else Wheel.Scroll_Area /= Below,
                             Pair & ": the wheel scrolls nothing of the one below");
                  end;
               end;
            end if;
         end loop;
      end loop;

      --  The keyboard, over every pair the window can open together: the one
      --  above is the model's topmost, and Escape closes it alone.
      for Upper of UI.Overlay_Stack loop
         for Lower of UI.Overlay_Stack loop
            if Place (Upper) < Place (Lower) then
               declare
                  Model   : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
                  Pair    : constant String := Upper'Image & " over " & Lower'Image;
                  Top     : UI.Input_Overlay;
                  Routed  : Files.Controller.Controller_Result;
                  pragma Unreferenced (Routed);
               begin
                  Files.Model.Selection.Select_Visible (Model, 1);
                  if Open (Model, Lower) and then Open (Model, Upper)
                    and then Is_Open (Model, Lower)
                    and then Is_Open (Model, Upper)
                  then
                     Pairs_Open := Pairs_Open + 1;
                     Assert (Files.Model.Topmost_Overlay (Model, Top) and then Top = Upper,
                             Pair & ": the one above is topmost");
                     Routed := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Escape);
                     Assert (not Is_Open (Model, Upper), Pair & ": Escape closes the one above");
                     Assert (Is_Open (Model, Lower), Pair & ": and leaves the one below open");
                  end if;
               end;
            end if;
         end loop;
      end loop;
      --  Most pairs open together; fewer would mean the openings above broke.
      Assert (Pairs_Open >= 10, "pairs of overlays open together:" & Pairs_Open'Image);
   end Test_Overlay_Stack_Pairs;

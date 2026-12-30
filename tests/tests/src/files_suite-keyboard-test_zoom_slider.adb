with A11y.Range_Controls;
with Files.Application.Windows.Testing;
with Files.Application.Zoom_Ranges;
with Files.Types;
with Guikit.Draw;
with Files.Events;
with Files.Input_Actions;
with Files.Preference_Types;
with Files.Rendering.Layouts;
with Files_Suite.Support.Models;
with Guikit.Layout;
separate (Files_Suite.Keyboard)
   --  The bottom bar's icon zoom slider: it takes room in a wide bar only,
   --  runs from the least zoom to the most, a press on it begins its drag,
   --  and the zoom it asks for goes to the shown view alone.
   procedure Test_Zoom_Slider (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files.Preference_Types;
      use type Files.Input_Actions.Input_Action_Kind;
      Line_Height : constant Positive := Guikit.Layout.Reference_Line_Height;
      Wide   : constant Guikit.Layout.Bottom_Bar_Layout :=
        Files.Rendering.Layouts.Calculate_Bottom_Bar_Layout (1600, Files.Types.Sort_Name, Line_Height);
      Narrow : constant Guikit.Layout.Bottom_Bar_Layout :=
        Files.Rendering.Layouts.Calculate_Bottom_Bar_Layout (420, Files.Types.Sort_Name, Line_Height);
      Slider : constant Files.Rendering.Layouts.Zoom_Slider_Span := Files.Rendering.Layouts.Zoom_Slider_Of (Wide);
      Icons  : Files.Rendering.Zoom_Limits renames Files.Rendering.Layouts.Icon_Zoom_Limits;
      Track_X, Track_W : Natural;
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      type Zooms is array (1 .. 4) of Positive;

      --  A screen reader reads the slider's value and range, and sets it.
      procedure Check_Screen_Reader is
         package Ranges renames A11y.Range_Controls;
         Window : constant Files.Application.Window_Key := Files.Application.New_Window_Key;
         Node   : Natural := 0;

         function Read (Own : Boolean := True) return Ranges.Descriptor is
            Frame   : constant Files.Rendering.Frame_Commands :=
              Files.Rendering.Build_Frame_Commands
                (Files.Rendering.Build_Snapshot (Model, Settings), 1600, 800, Line_Height);
            Details : Guikit.Draw.Accessibility_Detail_Vectors.Vector;
         begin
            Node := 0;
            for Index in 1 .. Frame.Accessibility.Last_Index loop
               if Frame.Accessibility (Index).Role = Guikit.Draw.Role_Slider then
                  Node := Index;
               end if;
            end loop;
            Assert (Node > 0, "the frame has a slider for the screen reader");
            Details := Files.Application.Zoom_Ranges.Details_Of
              (Nodes     => Frame.Accessibility,
               Own_Nodes => (if Own then Frame.Accessibility.Last_Index else 0),
               Window    => Window,
               View      => Files.Model.View_Mode_Of (Model),
               Active    => Frame.Slider,
               Other     => Frame.Slider);
            Files_Suite.Support.Assert_Equal (Details.Last_Index, Node, "the slider's node has a value");
            return Ranges.Decode (Details (Node).Value);
         end Read;

         Told : Ranges.Descriptor;
      begin
         Ranges.Clear;
         Settings.Icon_Zoom (Large_Icons) := 120;
         Told := Read;
         Files_Suite.Support.Assert_Equal (Told.Current, 120, "the zoom is read");
         Files_Suite.Support.Assert_Equal (Told.Minimum, Files.Settings.Min_Icon_Zoom, "with the least");
         Files_Suite.Support.Assert_Equal (Told.Maximum, Files.Settings.Max_Icon_Zoom, "and the most");
         Files_Suite.Support.Assert_Equal (Told.Step, Files.Settings.Icon_Zoom_Step, "and the step");
         Assert (not Read (Own => False).Writable, "the other pane's is only read");

         Assert (Ranges.Submit (Told, 180.0), "a step on the slider is taken");
         Files.Application.Windows.Testing.Answer_Zoom_Requests (Model, Settings, Window);
         Files_Suite.Support.Assert_Equal (Settings.Icon_Zoom (Large_Icons), 180, "and zooms the shown view");
         Files_Suite.Support.Assert_Equal (Read.Current, 180, "which is then read");

         --  A zoom between two steps is told as the nearest one, so the step
         --  after it is one that is taken.
         Settings.Icon_Zoom (Large_Icons) := 123;
         Told := Read;
         Files_Suite.Support.Assert_Equal (Told.Current, 120, "a zoom between steps is told as the nearest");
         Assert (Ranges.Submit (Told, Long_Float (Told.Current + Told.Step)), "the next step is taken");

         --  Read in one view, it does not zoom another.
         Files.Model.Set_View_Mode (Model, Details);
         Files.Application.Windows.Testing.Answer_Zoom_Requests (Model, Settings, Window);
         Files_Suite.Support.Assert_Equal
           (Settings.Icon_Zoom (Details), Files.Settings.Default_Icon_Zoom, "a view shown since keeps its zoom");
         Files_Suite.Support.Assert_Equal (Settings.Icon_Zoom (Large_Icons), 123, "and the one left keeps its own");
         Ranges.Clear;
      exception
         when others =>
            Ranges.Clear;
            raise;
      end Check_Screen_Reader;
   begin
      Assert (Slider.Width > 0, "a wide bottom bar has the slider");
      Files_Suite.Support.Assert_Equal
        (Slider.X + Slider.Width, Wide.Info_Pane_X, "it sits just before the Info button");
      Files_Suite.Support.Assert_Equal
        (Files.Rendering.Layouts.Zoom_Slider_Of (Narrow).Width, 0, "a narrow bar keeps its room for the status");

      Files.Rendering.Layouts.Zoom_Slider_Track (Slider, Line_Height, Track_X, Track_W);
      Files_Suite.Support.Assert_Equal
        (Files.Rendering.Layouts.Zoom_At_X (Track_X, Slider, Line_Height, Icons), Files.Settings.Min_Icon_Zoom,
         "the track's left end is the least zoom");
      Files_Suite.Support.Assert_Equal
        (Files.Rendering.Layouts.Zoom_At_X (Track_X + Track_W + 50, Slider, Line_Height, Icons),
         Files.Settings.Max_Icon_Zoom,
         "past its right end is the most");
      for Zoom of Zooms'(Files.Settings.Min_Icon_Zoom, 100, 150, Files.Settings.Max_Icon_Zoom) loop
         Files_Suite.Support.Assert_Equal
           (Files.Rendering.Layouts.Zoom_At_X
              (Files.Rendering.Layouts.Zoom_Knob_X (Zoom, Slider, Line_Height, Icons), Slider, Line_Height, Icons),
            Zoom, "a zoom's knob asks for that zoom again");
      end loop;
      Assert (Files.Rendering.Layouts.Zoom_Knob_X (100, Slider, Line_Height, Icons) < Track_X + Track_W / 2,
              "100 % lies left of the middle, as the scale is of ratios");

      --  A press on the slider begins its drag.
      declare
         Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
         Action   : constant Files.Input_Actions.Input_Action :=
           Files.Events.Translate_Click
             (Snapshot, Files.Rendering.Build_Frame_Commands (Snapshot, 1600, 800, Line_Height),
              Slider.X + Slider.Width / 2,
              Files.Rendering.Layouts.Bottom_Bar_Y (800, Line_Height) + 2,
              1600, 800, Line_Height => Line_Height);
      begin
         Assert (Action.Kind = Files.Input_Actions.Zoom_Slider_Begin_Input_Action, "a press on it begins the drag");
      end;

      Files.Model.Set_View_Mode (Model, Large_Icons);
      Files.Interaction.Set_Icon_Zoom_To (Model, Settings, "", 170, Result);
      Assert (Result.Settings_Changed, "the slider's zoom takes");
      Files_Suite.Support.Assert_Equal (Settings.Icon_Zoom (Large_Icons), 170, "the shown view takes it");
      Files_Suite.Support.Assert_Equal (Settings.Icon_Zoom (Details), Files.Settings.Default_Icon_Zoom, "others keep");
      Files.Interaction.Set_Icon_Zoom_To (Model, Settings, "", 170, Result);
      Assert (not Result.Settings_Changed, "the same zoom again changes nothing");
      Files.Interaction.Set_Icon_Zoom_To (Model, Settings, "", 9_000, Result);
      Files_Suite.Support.Assert_Equal
        (Settings.Icon_Zoom (Large_Icons), Files.Settings.Max_Icon_Zoom, "held to the most");
      Check_Screen_Reader;
   end Test_Zoom_Slider;

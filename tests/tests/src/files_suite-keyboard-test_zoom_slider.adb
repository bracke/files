with Files.Types;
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
      Icons  : Files.Rendering.Layouts.Zoom_Limits renames Files.Rendering.Layouts.Icon_Zoom_Limits;
      Track_X, Track_W : Natural;
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      type Zooms is array (1 .. 4) of Positive;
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
   end Test_Zoom_Slider;

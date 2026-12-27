with Files.Model.Info_Pane;
with Files.Model.Quick_Look;
with Files.Quick_Look;
with Files.Model.Root_Selector;
with Files.Model.Sort_Menu;
with Files.Input_Actions;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;
separate (Files_Suite.Interaction)
   --  An overlay on top answers its own buttons and no other command a
   --  click from an older frame translated to: the root selector its drive
   --  button, the sort menu its sort rows (Commands.Overlay_Buttons). A
   --  command another overlay owns, or one for the view beneath, changes
   --  nothing while it covers the view.
   procedure Test_Overlay_Buttons_Admit_Their_Own (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Types.Sort_Field;
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;
      Roots    : Files.Types.String_Vectors.Vector;
      Sorted   : Files.Types.Sort_Field;

      procedure Click (Command : Files.Commands.Command_Id) is
      begin
         Files.Interaction.Apply_Input_Action
           (Model, Settings, "",
            (Kind => Files.Input_Actions.Command_Input_Action, Command => Command),
            Guikit.Input.No_Modifiers, Result);
      end Click;

      function Ignored return Boolean is (Files.Controller."=" (Result.Status, Files.Controller.Controller_Ignored));
   begin
      Roots.Append (Ada.Strings.Unbounded.To_Unbounded_String (Files_Suite.Support.Disk.Root));
      Sorted := Files.Model.Sort_Field_Of (Model);

      --  The root selector on top.
      Files.Model.Root_Selector.Open (Model, Roots);
      Click (Files.Commands.Toggle_Info_Pane_Command);
      Assert (Ignored and then not Files.Model.Info_Pane.Info_Pane_Is_Open (Model)
              and then Files.Model.Root_Selector.Is_Open (Model),
              "a view command is not run under the root selector");
      Click ((if Sorted = Files.Types.Sort_Size then Files.Commands.Sort_By_Name_Command
              else Files.Commands.Sort_By_Size_Command));
      Assert (Ignored and then Files.Model.Sort_Field_Of (Model) = Sorted
              and then Files.Model.Root_Selector.Is_Open (Model),
              "a stale sort-menu row is not run under the root selector");
      Click (Files.Commands.Select_Drive_Command);
      Assert (not Ignored and then not Files.Model.Root_Selector.Is_Open (Model),
              "the root selector answers its own drive button");

      --  The sort menu on top.
      Files.Model.Sort_Menu.Toggle (Model);
      Assert (Files.Model.Sort_Menu.Is_Open (Model), "the sort menu opens");
      Click (Files.Commands.Select_Drive_Command);
      Assert (Ignored and then not Files.Model.Root_Selector.Is_Open (Model)
              and then Files.Model.Sort_Menu.Is_Open (Model),
              "a stale drive button is not run under the sort menu");
      Click (Files.Commands.Toggle_Info_Pane_Command);
      Assert (Ignored and then not Files.Model.Info_Pane.Info_Pane_Is_Open (Model),
              "a view command is not run under the sort menu");
      Click ((if Sorted = Files.Types.Sort_Size then Files.Commands.Sort_By_Name_Command
              else Files.Commands.Sort_By_Size_Command));
      Assert (not Ignored and then Files.Model.Sort_Field_Of (Model) /= Sorted,
              "the sort menu answers its own rows");

      --  Quick Look on top, over an image.
      declare
         Content : Files.Quick_Look.Quick_Look_Content;
      begin
         Content.Kind := Files.Quick_Look.Image_Content;
         Files.Model.Quick_Look.Open (Model, Content);
         Click (Files.Commands.Toggle_Preview_Full_Size_Command);
         Assert (not Ignored and then Files.Model.Quick_Look.Full_Size (Model),
                 "Quick Look answers its full-size button");
         Click (Files.Commands.Toggle_Full_Screen_Command);
         Assert (not Ignored and then Files.Model.Full_Screen (Model),
                 "Quick Look answers its full-screen button");
         Click (Files.Commands.Toggle_Info_Pane_Command);
         Assert (Ignored and then not Files.Model.Info_Pane.Info_Pane_Is_Open (Model)
                 and then Files.Model.Quick_Look.Is_Open (Model),
                 "a view command is not run under Quick Look");
      end;
   end Test_Overlay_Buttons_Admit_Their_Own;

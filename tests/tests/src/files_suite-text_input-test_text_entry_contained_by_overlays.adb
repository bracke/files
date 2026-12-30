with Files.Model.Filtering;
with Files.UI_Types;
with Files.Input_Actions;
with Files.Overlays.Settings_Form;
with Files.Model.Testing;
with Files.Model.Command_Palette;
with Files.Model.Context_Menu;
with Files.Model.Label_Picker;
with Files.Model.Quick_Look;
with Files.Model.Settings_Pane;
with Files.Model.Sort_Menu;
with Files.Model.Tree_Panel;
with Files.Settings.Path_References;
with Files_Suite.Support.Models;
separate (Files_Suite.Text_Input)
   procedure Test_Text_Entry_Contained_By_Overlays
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Roots    : Files.Types.String_Vectors.Vector;
      Sources  : Files.Types.String_Vectors.Vector;

      procedure Prepare_Background is
      begin
         Files.Model.Filtering.Set_Filter (Model, "");
         Files.Model.Selection.Reset_Type_Ahead (Model);
         Files_Suite.Support.Models.Select_Name (Model, "Alpha.txt");
         --  A retained field focus makes this exercise hidden-field editing as
         --  well as the no-focus grid type-ahead path.
         Files.Model.Focus_Filter_Input (Model);
      end Prepare_Background;

      procedure Assert_Contained (Name : String) is
         Text_Outcome : constant Files.Controller.Controller_Result :=
           Files.Controller.Append_Focused_Text (Model, "G");
         Click_Outcome : Files.Controller.Controller_Result;
         Reduced       : Files.Interaction.Interaction_Result;
         Path_Before   : constant String := Files.Model.Current_Path (Model);
         Favorite_Before : constant Boolean :=
           Files.Settings.Path_References.Is_Favorite (Settings, Path_Before);
         Scope_Before : constant Files.UI_Types.Search_Scope :=
           Files.Model.Filtering.Search_Scope_Of (Model);
      begin
         Files_Suite.Support.Assert_Equal
           (Text_Outcome.Status,
            Files.Controller.Controller_Ignored,
            Name & " ignores native character input");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Filtering.Filter_Text (Model),
            "",
            Name & " leaves a hidden focused field unchanged");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Selection.Type_Ahead_Buffer (Model),
            "",
            Name & " leaves grid type-ahead unchanged");
         Files_Suite.Support.Assert_Equal
           (Files.Model.Selection.Selected_Name (Model),
            "Alpha.txt",
            Name & " leaves the grid selection unchanged");

         Click_Outcome :=
           Files.Controller.Handle_Text_Click
             (Model, Files.UI_Types.Focus_Filter_Input, 0);
         Assert
           (Click_Outcome.Status = Files.Controller.Controller_Ignored
            and then Files.Model.Filtering.Filter_Text (Model) = "",
            Name & " rejects a delayed background text-field click");

         Click_Outcome :=
           Files.Controller.Handle_Item_Click
             (Model, Settings, Visible_Index => 2);
         Assert
           (Click_Outcome.Status = Files.Controller.Controller_Ignored
            and then Files.Model.Selection.Selected_Name (Model) = "Alpha.txt",
            Name & " rejects a delayed background item click");

         Click_Outcome :=
           Files.Controller.Handle_Breadcrumb_Click (Model, Settings, 1);
         Assert
           (Click_Outcome.Status = Files.Controller.Controller_Ignored
            and then Files.Model.Current_Path (Model) = Path_Before,
            Name & " rejects a delayed breadcrumb click");

         Files.Interaction.Apply_Input_Action
           (Model, Settings, "",
            (Kind => Files.Input_Actions.Path_Favorite_Toggle_Input_Action),
            Guikit.Input.No_Modifiers, Reduced);
         Assert
           (Files.Settings.Path_References.Is_Favorite (Settings, Path_Before) = Favorite_Before
            and then not Reduced.Settings_Changed,
            Name & " rejects a delayed path-star click");

         Files.Interaction.Apply_Input_Action
           (Model, Settings, "",
            (Kind => Files.Input_Actions.Search_Option_Input_Action, Search_Option => 2),
            Guikit.Input.No_Modifiers, Reduced);
         Assert
           (Files.Model.Filtering.Search_Scope_Of (Model) = Scope_Before,
            Name & " rejects a delayed choice in the search bar's menu");
      end Assert_Contained;
   begin
      Roots.Append
        (Ada.Strings.Unbounded.To_Unbounded_String (Files.Model.Current_Path (Model)));
      Sources.Append (Ada.Strings.Unbounded.To_Unbounded_String ("/tmp/source"));

      Prepare_Background;
      Files.Overlays.Settings_Form.Begin_Edit (Model, Settings);
      Files.Model.Cancel_Focus_Or_Edit (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Focus (Model),
         Files.UI_Types.Focus_None,
         "the settings pane can remain open after focus is cancelled");
      Assert_Contained ("an unfocused settings pane");
      Files.Model.Settings_Pane.Close (Model);

      Prepare_Background;
      Files.Model.Command_Palette.Open (Model);
      Files.Model.Cancel_Focus_Or_Edit (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Focus (Model),
         Files.UI_Types.Focus_None,
         "the command palette can remain open after focus is cancelled");
      Assert_Contained ("an unfocused command palette");
      Files.Model.Command_Palette.Close (Model);

      Files.Overlays.Settings_Form.Begin_Edit (Model, Settings);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Focus (Model),
         Files.UI_Types.Focus_Settings_Input,
         "opening settings focuses its input surface");
      Files.Model.Command_Palette.Open (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Focus (Model),
         Files.UI_Types.Focus_Command_Palette,
         "the command palette takes focus above settings");
      Files.Model.Command_Palette.Close (Model);
      Files_Suite.Support.Assert_Equal
        (Files.Model.Focus (Model),
         Files.UI_Types.Focus_Settings_Input,
         "closing the command palette restores settings focus");
      Files.Model.Settings_Pane.Close (Model);

      Prepare_Background;
      Files.Model.Root_Selector.Open (Model, Roots);
      Assert_Contained ("the root selector");
      Files.Model.Root_Selector.Close (Model);

      Prepare_Background;
      Files.Model.Sort_Menu.Toggle (Model);
      Assert_Contained ("the sort menu");
      Files.Model.Sort_Menu.Close (Model);

      Prepare_Background;
      Files.Model.Context_Menu.Open (Model, 10, 10, Files.UI_Types.Context_Menu_Empty);
      Assert_Contained ("the context menu");
      Files.Model.Context_Menu.Close (Model);

      Prepare_Background;
      Files.Model.Label_Picker.Open (Model);
      Assert_Contained ("the label picker");
      Files.Model.Label_Picker.Close (Model);

      Prepare_Background;
      Files.Model.Quick_Look.Toggle (Model);
      Assert (Files.Model.Quick_Look.Is_Open (Model), "Quick Look opens for the containment test");
      Assert_Contained ("Quick Look");
      Files.Model.Quick_Look.Close (Model);

      Prepare_Background;
      Files.Model.Tree_Panel.Begin_Pick
        (Model, Files.Model.Pick_Copy, Sources, Files.Model.Current_Path (Model));
      Assert_Contained ("the destination picker");
      Files.Model.Testing.Clear_Tree_Pick (Model);
   end Test_Text_Entry_Contained_By_Overlays;

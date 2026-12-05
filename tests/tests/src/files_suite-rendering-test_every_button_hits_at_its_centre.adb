with Files_Suite.Support.Disk;
with Files.Application.Window_Policy;
with Files.Model.Context_Menu;
with Files.Model.Info_Pane;
with Files.Model.Root_Selector;
with Files.Model.Sort_Menu;
with Files.Model.Tree_Panel;
with Files_Suite.Support.Models;
with Guikit.Mirroring;
separate (Files_Suite.Rendering)
   --  A screen reader activates a button or a row (a menu's, a list's) by
   --  clicking its node's centre (Perform_Accessibility_Request): every
   --  enabled one a frame lays out
   --  must answer a click there -- in every frame state, at a small and a
   --  large line height, and mirrored as a right-to-left locale draws it
   --  (the node's box is where it is shown, reflected back as a pointer's
   --  position is, Window_Policy.Frame_X).
   procedure Test_Every_Button_Hits_At_Its_Centre (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Width    : constant := 1100;
      Height   : constant := 760;

      type Positive_Array is array (Positive range <>) of Positive;

      --  The frame states Build_Frame_Commands draws. The palette and the
      --  settings pane are the window layer's (Append_Modal_Backdrop clears
      --  the frame's nodes under them and their own go over it).
      type Frame_State is
        (Plain, Details, Info_Pane, Tree_Panel, Sort_Menu, Item_Menu, Root_Selector);

      function Model_In (State : Frame_State) return Files.Model.Window_Model is
         Model : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      begin
         Files.Model.Selection.Select_Visible (Model, 1);
         case State is
            when Plain =>
               null;
            when Details =>
               Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
            when Info_Pane =>
               Files.Model.Info_Pane.Toggle_Info_Pane (Model);
            when Tree_Panel =>
               Files.Model.Tree_Panel.Open (Model);
            when Sort_Menu =>
               Files.Model.Sort_Menu.Toggle (Model);
            when Item_Menu =>
               Files.Model.Context_Menu.Open (Model, 200, 200, Files.UI_Types.Context_Menu_Item);
            when Root_Selector =>
               declare
                  Roots : Files.Types.String_Vectors.Vector;
               begin
                  Roots.Append (To_Unbounded_String (Files_Suite.Support.Disk.Root));
                  Files.Model.Root_Selector.Open (Model, Roots);
               end;
         end case;
         return Model;
      end Model_In;

      procedure Check (State : Frame_State; Line_Height : Positive; Mirrored : Boolean) is
         Model   : constant Files.Model.Window_Model := Model_In (State);
         Snap    : constant View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
         Frame   : constant Frame_Commands := Build_Frame_Commands (Snap, Width, Height, Line_Height);
         Buttons : Natural := 0;
         Context : constant String :=
           Frame_State'Image (State) & " at" & Line_Height'Image & (if Mirrored then ", mirrored" else "");
         --  The nodes as shown: the window reflects them in a mirrored
         --  layout as it presents the frame (Present_Frame).
         Shown   : Guikit.Draw.Accessibility_Node_Vectors.Vector := Frame.Accessibility;
      begin
         if Mirrored then
            Guikit.Mirroring.Mirror (Shown, Width);
         end if;
         for Node of Shown loop
            --  A row counts in a menu or list on top, whose rows are its
            --  choices; the info pane's rows only name what is selected.
            if (Node.Role = Guikit.Draw.Role_Button
                or else (Node.Role = Guikit.Draw.Role_List_Item and then State in Sort_Menu .. Root_Selector))
              and then Node.Enabled and then Node.Width > 0
              and then Node.Height > 0
            then
               declare
                  Shown_X : constant Natural := Node.X + Node.Width / 2;
                  Action  : constant Files.Input_Actions.Input_Action :=
                    Files.Events.Translate_Click
                      (Snapshot    => Snap,
                       Frame       => Frame,
                       X           => Files.Application.Window_Policy.Frame_X (Shown_X, Width),
                       Y           => Node.Y + Node.Height / 2,
                       Width       => Width,
                       Height      => Height,
                       Line_Height => Line_Height);
               begin
                  Buttons := Buttons + 1;
                  Assert (Action.Kind /= Files.Input_Actions.No_Input_Action,
                          Context & ": the " & Node.Role'Image & " """ & To_String (Node.Name)
                          & """ answers a click at its centre");
               end;
            end if;
         end loop;
         Assert (Buttons > 0, Context & ": the frame lays out something to click");
      end Check;
   begin
      for Mirrored in Boolean loop
         Guikit.Mirroring.Set_Mirrored_Layout (Mirrored);
         for State in Frame_State loop
            for Line_Height of Positive_Array'(20, 40) loop
               Check (State, Line_Height, Mirrored);
            end loop;
         end loop;
      end loop;
      Guikit.Mirroring.Set_Mirrored_Layout (False);
   exception
      when others =>
         Guikit.Mirroring.Set_Mirrored_Layout (False);
         raise;
   end Test_Every_Button_Hits_At_Its_Centre;

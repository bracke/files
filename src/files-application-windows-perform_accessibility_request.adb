with Files.Input_Actions;
with Files.Rendering.Layouts.Tabs;
with Guikit.Accessibility;
with Files.Model.Settings_Pane;
separate (Files.Application.Windows)
   procedure Perform_Accessibility_Request
     (Runtime : in out Runtime_Window;
      Item    : A11y.Hosts.Request)
   is
      use type A11y.Hosts.Request_Kind;
      use type Files.Rendering.Layouts.Tabs.Tab_Part;
      Box      : constant Guikit.Accessibility.Pixel_Box := Guikit.Accessibility.Box_Of (Item);
      Geometry : constant Window_Geometry := Geometry_Of (Runtime);
   begin
      if Runtime.Handle = null or else Geometry.Frame_W = 0 or else Geometry.Frame_H = 0 then
         return;
      end if;
      declare
         --  A text field is focused, not clicked at its centre (which may
         --  lie on a breadcrumb or the search-scope chip). The node's box is
         --  where it is shown: reflected back in a mirrored layout.
         Field : constant Files.Input_Actions.Input_Action :=
           Files.Application.Window_Policy.Field_Request
             (Box.X, Box.Y, Box.Width, Box.Height,
              Natural (Geometry.Frame_W),
              Files.Rendering.Layouts.Toolbar_Y
                (Runtime.View.Snapshots (Hit_Slot (Runtime)),
                 Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size)),
              Files.Rendering.Cell_Height_For (Runtime.Font_Pixel_Size));
      begin
         if Field.Kind /= Files.Input_Actions.No_Input_Action then
            Dispatch_Click_Action (Runtime, Field, Guikit.Input.No_Modifiers);
            return;
         end if;
      end;
      declare
         --  Node rectangles are framebuffer pixels, as shown: hit-tested
         --  there, at the node's centre.
         At_Centre : constant Hit_Position :=
           Frame_Hit_Position
             (Runtime, Geometry,
              X => Guikit.Accessibility.Centre_X (Item),
              Y => Guikit.Accessibility.Centre_Y (Item));
         Action   : Files.Input_Actions.Input_Action :=
           Click_Action_At (Runtime, At_Centre, Guikit.Input.No_Modifiers);
         --  Activate opens an item (a double-click) or sorts by a header;
         --  Select and Focus are the single click.
         Activate : constant Boolean := Item.Kind = A11y.Hosts.Activate_Request;
         Top      : Files.Model.Input_Overlay;
         Bar      : constant Files.Rendering.Layouts.Tabs.Tab_Hit :=
           (if not At_Centre.Inside or else Box.Width >= Natural (Geometry.Frame_W)
              or else Files.Model.Topmost_Overlay (Runtime.Model, Top) then (others => <>)
            else Gestures.Tab_Bar_Hit (Runtime, Geometry, At_Centre.X, At_Centre.Y));
      begin
         --  (The tab list's own node, as wide as the window, is none of them.)
         --  A tab is shown however it is asked for; the bar's buttons are
         --  pressed only when activated, not as the reader passes them.
         if Bar.Part /= Files.Rendering.Layouts.Tabs.No_Part then
            if Activate or else Bar.Part = Files.Rendering.Layouts.Tabs.Tab_Part_Name then
               Gestures.Press_Tab_Bar (Runtime, Bar);
            end if;
            return;
         end if;
         Action := Files.Application.Window_Policy.Accessibility_Action (Action, Activate);
         Files.Diagnostics.Trace
           ("Files.Application.Windows",
            --  A developer trace: field=value pairs, no prose.
            "x=" & Natural'Image (Box.X) & ',' & "y=" & Natural'Image (Box.Y)
            & ',' & "action=" & Files.Input_Actions.Input_Action_Kind'Image (Action.Kind)
            & ',' & "item="
            & (if Action.Kind = Files.Input_Actions.Item_Click_Input_Action then Action.Item_Index'Image else " 0"));
         Dispatch_Click_Action (Runtime, Action, Guikit.Input.No_Modifiers);
         Files.Diagnostics.Trace
           ("Files.Application.Windows",
            "selected=" & Natural'Image (Files.Model.Selection.Selected_Count (Runtime.Model)));

         --  GuiKit now exposes the switch or choice itself as the target.
         --  Its settings click already applied the change. A second Space
         --  would toggle it back or advance to the next option.
         if Action.Kind /= Files.Input_Actions.Settings_Click_Input_Action
           and then Files.Application.Window_Policy.Activation_Presses_Space
             (Activate, Files.Model.Focus (Runtime.Model), Files.Model.Settings_Pane.Focused_Kind (Runtime.Model))
         then
            declare
               Consumed : Boolean;
            begin
               Fire_Key (Runtime, Guikit.Input.Key_Space, Guikit.Input.No_Modifiers, Consumed);
            end;
         end if;
      end;
   end Perform_Accessibility_Request;

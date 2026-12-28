separate (Files.Rendering.Build_Frame_Commands)
   --  The toolbar: its buttons, then its fields.
   procedure Draw_Toolbar is
      Toolbar_Top  : constant Natural := Toolbar_Y (Layout);
      Toolbar_Foot : constant Natural := Guikit.Layout.Saturating_Add (Toolbar_Top, Layout.Toolbar_Height);

      --  A toolbar field's state drawn over its box: the border while it is
      --  focused or its text is invalid (in the error colour then), else the
      --  hover border; the pressed border; and while focused the focus ring
      --  and the caret, Caret_X pixels from the text's left edge.
      procedure Draw_Field_State
        (Region  : Field_Text_Region;
         Focused : Boolean;
         Valid   : Boolean;
         Caret_X : Natural)
      is
         Box_X : constant Natural := Region.Field_X;
         Box_W : constant Natural := Region.Field_Width;
      begin
         if Focused or else not Valid then
            Add_Border
              (Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H, (if Valid then Border_Color else Input_Error_Color));
         elsif Is_Hovered (Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H)
         then
            Add_Border (Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H, Hover_Color);
         end if;
         if Is_Pressed (Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H) then
            Add_Border (Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H, Pressed_Color);
         end if;
         if Focused then
            Add_Focus_Ring (Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H);
            Add_Caret (Region, Toolbar_Input_Y, Toolbar_Input_H, Caret_X);
         end if;
      end Draw_Field_State;

      --  One of the toolbar's buttons, the pads on either side of the
      --  navigation/file-action boundary wider so the gap is visible.
      procedure Draw_Left_Button (Index : Toolbar_Button_Index) is
         Command : constant Files.Commands.Registered_Command_Id := Toolbar_Button_Commands (Index);
      begin
         Draw_Toolbar_Button
           (Command      => Command,
            X            => Guikit.Layout.Toolbar_Left_Button_X (Toolbar, Index),
            Y            => Toolbar_Input_Y,
            Button_W     => Guikit.Layout.Toolbar_Left_Button_Width (Toolbar, Index),
            Button_H     =>
              (if Toolbar_Input_Y >= Toolbar_Foot
               then 0
               else Natural'Min (Toolbar_Input_H, Toolbar_Foot - Toolbar_Input_Y)),
            Group_Before => Index = First_File_Action_Button,
            Group_After  => Index = First_File_Action_Button - 1,
            Enabled      => Snapshot.Command_Enabled (Command),
            Live         => Toggles_Topmost_Overlay (Command));
      end Draw_Left_Button;

      procedure Draw_Path_Bar is separate;
      procedure Draw_Filter_Field is separate;
      procedure Draw_Preview_Search is separate;
   begin
      --  A preview's window has the preview's buttons in its toolbar, drawn
      --  with the preview (Draw_Quick_Look), and the field that searches it.
      if Snapshot.Preview_Window then
         if Snapshot.Quick_Look.Open and then Snapshot.Quick_Look.Searchable then
            Draw_Preview_Search;
         end if;
         return;
      end if;
      for Button_Index in Toolbar_Button_Index loop
         Draw_Left_Button (Button_Index);
      end loop;

      --  Vertical divider between navigation group (drives/home/back/forward)
      --  and file-action group (create/delete) so the two groups read as
      --  distinct sets of controls.
      if Layout.Toolbar_Height > 0 then
         declare
            Group_Boundary_X : constant Natural :=
              Guikit.Layout.Toolbar_Left_Button_X (Toolbar, First_File_Action_Button);
            Divider_H : constant Natural :=
              Natural'Max (1, Layout.Toolbar_Height / 3);
            Divider_Y : constant Natural :=
              Guikit.Layout.Saturating_Add
                (Toolbar_Top,
                 Guikit.Layout.Saturating_Add
                   (Centered (Layout.Toolbar_Height, Divider_H),
                    Guikit.Layout.Scaled (Toolbar_Icon_Drop, Line_Height)));
         begin
            if Group_Boundary_X > 0
              and then Group_Boundary_X < Toolbar.Middle_X
            then
               Add_Rect (Group_Boundary_X, Divider_Y, 1, Divider_H, Border_Color);
            end if;
         end;
      end if;
      Draw_Path_Bar;
      Draw_Filter_Field;
   end Draw_Toolbar;

with Guikit.Text_Fields;
separate (Files.Rendering.Build_Frame_Commands)
   --  The toolbar: its buttons, then its fields.
   procedure Draw_Toolbar is
      Toolbar_Top  : constant Natural := Toolbar_Y (Snapshot, Line_Height);
      Toolbar_Foot : constant Natural := Guikit.Layout.Saturating_Add (Toolbar_Top, Layout.Toolbar_Height);

      --  A toolbar field's state drawn over its box, the caret Caret_X pixels
      --  from the text's left edge.
      procedure Draw_Field_State
        (Region  : Field_Text_Region;
         Focused : Boolean;
         Valid   : Boolean;
         Caret_X : Natural)
      is
         Box_X : constant Natural := Region.Field_X;
         Box_W : constant Natural := Region.Field_Width;
      begin
         Guikit.Widgets.Draw_Field_State
           (Result.Rectangles, Layout.Width, Layout.Height, Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H,
            Caret_X     => Guikit.Layout.Saturating_Add (Region.X, Caret_X),
            Line_Height => Line_Height,
            Focused     => Focused,
            Hovered     => Is_Hovered (Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H),
            Pressed     => Is_Pressed (Box_X, Toolbar_Input_Y, Box_W, Toolbar_Input_H),
            Valid       => Valid);
      end Draw_Field_State;

      --  The highlight behind what is selected in a focused toolbar field.
      procedure Draw_Selected (Region : Field_Text_Region; Content : String; View : Guikit.Text_Fields.View) is
      begin
         Guikit.Widgets.Draw_Field_Selection
           (Result.Rectangles, Layout.Width, Layout.Height, Region.X, Toolbar_Input_Text_Y, Region.Width,
            Toolbar_Input_Text_H, Content, Snapshot.Text_Selected_From, Snapshot.Text_Selected_To,
            View.Skip_Bytes, Line_Height);
      end Draw_Selected;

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
            On           =>
              Command = Files.Commands.Toggle_Folder_Tree_Command and then Snapshot.Tree_Panel_Open,
            Live         => Toggles_Topmost_Overlay (Command));
      end Draw_Left_Button;

      procedure Draw_Path_Bar is separate;
      procedure Draw_Filter_Field is separate;
      --  The button that takes a search field's text for an expression, or the
      --  one that opens the regexp helper.
      procedure Draw_Pattern_Button
        (Which               : Files.Search_Bar.Pattern_Control;
         X, Y, Width, Height : Natural;
         On                  : Boolean) is
      begin
         Add_Text_Button
           (X, Y, Width, Height, Files.Search_Bar.Pattern_Name_Key (Which),
            On      => On,
            Overlay => False,
            Caption => Files.Search_Bar.Pattern_Caption (Which));
         Add_Tooltip (X, Y, Width, Height, Files.Search_Bar.Pattern_Name_Key (Which));
      end Draw_Pattern_Button;

      procedure Draw_Preview_Search is separate;
      procedure Draw_Search_Bar is separate;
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

      --  Vertical divider between navigation group (drives/tree/home/back/forward)
      --  and file-action group (create/delete) so the two groups read as
      --  distinct sets of controls.
      if Layout.Toolbar_Height > 0 then
         declare
            Group_Boundary_X : constant Natural :=
              Guikit.Layout.Toolbar_Left_Button_X (Toolbar, First_File_Action_Button);
         begin
            if Group_Boundary_X > 0
              and then Group_Boundary_X < Toolbar.Middle_X
            then
               Guikit.Widgets.Draw_Toolbar_Divider
                 (Result.Rectangles, Layout.Width, Layout.Height, Group_Boundary_X, Toolbar_Top,
                  Layout.Toolbar_Height);
            end if;
         end;
      end if;
      Draw_Path_Bar;
      Draw_Filter_Field;
      Draw_Toolbar_Button
        (Command  => Files.Commands.Toggle_Search_Bar_Command,
         X        => Search_Bar_Button_X (Toolbar),
         Y        => Toolbar_Input_Y,
         Button_W => Toolbar.Button_Width,
         Button_H => Toolbar_Input_H,
         On       => Snapshot.Search_Bar_Open or else Snapshot.Search_Is_Narrowed);
      if Snapshot.Search_Bar_Open then
         Draw_Search_Bar;
      end if;
   end Draw_Toolbar;

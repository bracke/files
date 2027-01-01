with Files.Rendering.Layouts.Menus;
with Files.Rendering.Layouts;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Layouts.Tree;
separate (Files.Events)
   function Translate_Right_Click
     (Snapshot    : Files.Rendering.View_Snapshot;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
      return Input_Action
   is
      Layout : constant Files.Rendering.Layout_Metrics :=
        Files.Rendering.Layouts.Calculate_Layout (Snapshot, Width, Height, Line_Height);
      Menu   : constant Files.Rendering.Layouts.Menus.Context_Menu_Layout :=
        Files.Rendering.Layouts.Menus.Calculate_Context_Menu_Layout (Snapshot, Width, Height, Line_Height);
      --  The menu is drawn over the view: the item beneath it is not what a
      --  right click on it meant.
      Over_Menu : constant Boolean := Files.Rendering.Hit.Context_Menu_Contains (Menu, X, Y);
      In_Main   : constant Boolean := not Over_Menu and then Files.Rendering.Hit.On_Main_View (Layout, X, Y);
      Header    : constant Boolean :=
        In_Main and then Files.Rendering.Hit.Details_Header_Cell_At (Snapshot, Layout, X, Y, Line_Height).Present;
      Panel     : constant Files.Rendering.Layouts.Dialogs.Quick_Look_Layout :=
        Files.Rendering.Layouts.Dialogs.Calculate_Quick_Look_Layout
          (Layout, Line_Height, Whole => Snapshot.Preview_Window,
             Sound => Snapshot.Quick_Look.Sound.Shown);
      --  A preview's text, between its bars.
      In_Preview : constant Boolean :=
        not Over_Menu and then Snapshot.Quick_Look.Open and then Snapshot.Quick_Look.Searchable
        and then Y >= Panel.Body_Y and then Y < Guikit.Layout.Saturating_Add (Panel.Y, Panel.Height);

      --  The tree node of the saved search at the point, 0 when there is none.
      Search_Node : constant Natural :=
        (if Over_Menu or else not Snapshot.Tree_Panel_Open or else Snapshot.Tree_Pick_Active then 0
         else Files.Rendering.Hit.Saved_Search_At
                (Snapshot,
                 Files.Rendering.Layouts.Tree.Calculate_Tree_Row_Layout
                   (Snapshot, Files.Rendering.Layouts.Calculate_Tree_Panel_Layout (Snapshot, Layout, Line_Height),
                    Line_Height),
                 X, Y));
   begin
      if X >= Width or else Y >= Height then
         return No_Action;
      end if;
      return
        (Kind        => Right_Click_Input_Action,
         Menu_X      => X,
         Menu_Y      => Y,
         Clicked_On  =>
           (if Over_Menu then On_Context_Menu
            elsif In_Preview then On_Preview_Text
            elsif Search_Node /= 0 then On_Saved_Search
            elsif Header then On_Details_Header
            elsif In_Main then On_Main_View
            else Elsewhere),
         Target_Item =>
           (if In_Main
            then Files.Rendering.Hit.Item_At
                   (Files.Rendering.Layouts.Shown_Item_Layout (Snapshot, Layout, Line_Height), X, Y)
            else Search_Node));
   end Translate_Right_Click;

separate (Files.Rendering.Layouts)
   function Main_View_Max_Scroll
     (Main        : Main_View_Layout;
      Line_Height : Positive)
      return Natural is
   begin
      if not Main.Scrollbar_Visible then
         return 0;
      end if;
      --  In lines, enough to reach the last row period.
      return Main.Max_Scroll_Pixels / Line_Height + (if Main.Max_Scroll_Pixels mod Line_Height = 0 then 0 else 1);
   end Main_View_Max_Scroll;

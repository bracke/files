separate (Files.Rendering.Build_Frame_Commands)
   procedure Add_Overlay_Asset_Icon
     (Icon_Name : String;
      X         : Natural;
      Y         : Natural;
      Size      : Natural)
   is
      Draw_Size : constant Natural :=
        Natural'Min
          (Size,
           Natural'Min
             (Clipped_Size (X, Size, Layout.Width),
              Clipped_Size (Y, Size, Layout.Height)));
   begin
      if Draw_Size = 0 then
         return;
      end if;
      Result.Icons.Append
        ((Asset_Icon_Command (Icon_Name, X, Y, Draw_Size, Overlay => True) with delta
            Base_Color => Atlas_Base_Color (Icon_Name)));
   end Add_Overlay_Asset_Icon;

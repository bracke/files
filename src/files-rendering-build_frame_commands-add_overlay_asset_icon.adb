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
        (Icon_Command'
           (X                => X,
            Y                => Y,
            Size             => Draw_Size,
            Icon_Id          => To_Unbounded_String (Icon_Name),
            Theme_Name       => To_Unbounded_String (Icon_Theme_Name),
            Thumbnail_Width  => 0,
            Thumbnail_Height => 0,
            Thumbnail_Pixels => Guikit.Shared_Bytes.Empty,
            Overlay          => True,
            Draw_Width       => 0,
            Draw_Height      => 0,
            Base_Color       => Atlas_Base_Color (Icon_Name),
            others           => <>));
   end Add_Overlay_Asset_Icon;

separate (Files.Rendering.Layouts)
   function View_Mode_Segments return Guikit.Segmented.Segment_Vectors.Vector is
      Result : Guikit.Segmented.Segment_Vectors.Vector;
   begin
      for Mode in Files.Preference_Types.View_Mode loop
         Result.Append
           (Guikit.Segmented.Segment'
              (Label  =>
                 Ada.Strings.Unbounded.To_Unbounded_String
                   (Files.Localization.Text (Files.Commands.View_Short_Label_Key (Mode))),
               Pictured => True,
               others   => <>));
      end loop;
      return Result;
   end View_Mode_Segments;

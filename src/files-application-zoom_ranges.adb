with A11y.Range_Controls;

package body Files.Application.Zoom_Ranges is

   use type Guikit.Draw.Accessibility_Role;

   function Details_Of
     (Nodes     : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Own_Nodes : Natural;
      Window    : Files.Application.Window_Key;
      View      : Files.Preference_Types.View_Mode;
      Active    : Files.Rendering.Shown_Slider;
      Other     : Files.Rendering.Shown_Slider := (others => <>))
      return Guikit.Draw.Accessibility_Detail_Vectors.Vector
   is
      --  A zoom between two steps (an image at its own size) is told as the
      --  step nearest to it: a reader asks for what it was told and a step
      --  more or less, and only whole steps are taken.
      function Range_Of (Slider : Files.Rendering.Shown_Slider; Own : Boolean)
        return A11y.Range_Controls.Descriptor
      is
         Limits : Files.Rendering.Zoom_Limits renames Slider.Limits;
         Held   : constant Positive := Positive'Max (Limits.Least, Positive'Min (Limits.Most, Slider.Zoom));
      begin
         return
           (Id       => Natural (Window),
            Revision => Files.Preference_Types.View_Mode'Pos (View) + 1,
            Minimum  => Limits.Least,
            Maximum  => Limits.Most,
            Current  =>
              Positive'Min
                (Limits.Most, Limits.Least + (Held - Limits.Least + Limits.Step / 2) / Limits.Step * Limits.Step),
            Step     => Limits.Step,
            Writable => Own);
      end Range_Of;

      Result : Guikit.Draw.Accessibility_Detail_Vectors.Vector;
   begin
      if Window = 0 then
         return Result;
      end if;
      for Index in 1 .. Nodes.Last_Index loop
         if Nodes (Index).Role = Guikit.Draw.Role_Slider then
            declare
               Own    : constant Boolean := Index <= Own_Nodes;
               Slider : constant Files.Rendering.Shown_Slider := (if Own then Active else Other);
            begin
               if Slider.Zoom > 0 then
                  while Result.Last_Index < Index loop
                     Result.Append (Guikit.Draw.Accessibility_Detail'(others => <>));
                  end loop;
                  Result (Index).Value := A11y.Range_Controls.Encode (Range_Of (Slider, Own));
               end if;
            end;
         end if;
      end loop;
      return Result;
   end Details_Of;

   function Next (Item : out Zoom_Request) return Boolean is
      use Files.Preference_Types;
      Asked : A11y.Range_Controls.Request;
   begin
      Item := (others => <>);
      while A11y.Range_Controls.Take (Asked) loop
         if Asked.Value > 0
           and then Asked.Revision in 1 .. View_Mode'Pos (View_Mode'Last) + 1
         then
            Item :=
              (Window  => Files.Application.Window_Key (Asked.Id),
               View    => View_Mode'Val (Asked.Revision - 1),
               Percent => Asked.Value);
            return True;
         end if;
      end loop;
      return False;
   end Next;

end Files.Application.Zoom_Ranges;

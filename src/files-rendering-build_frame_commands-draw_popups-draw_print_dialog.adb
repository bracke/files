separate (Files.Rendering.Build_Frame_Commands.Draw_Popups)
--  The print dialog over a preview: the file, a row each for the printer,
--  the copies and the sides, how many pages it takes, Print and Cancel.
procedure Draw_Print_Dialog (Dialog : Files.Print_Types.Print_Dialog) is
   use Files.Print_Types;

   Place : constant Print_Dialog_Layout := Calculate_Print_Dialog_Layout (Layout, Line_Height);

   Name  : UString renames Snapshot.Quick_Look.Name;

   procedure Draw_Row (Row : Print_Row; Label_Key : String; Value : UString; Back, Forward : String) is
      At_Row : Print_Row_Layout renames Place.Rows (Row);
      Text_Y : constant Natural := At_Row.Value.Y + Centered (At_Row.Value.Height, Line_Height);
   begin
      if At_Row.Value.Height = 0 or else At_Row.Value.Width = 0 then
         return;
      end if;
      Add_Overlay_Text
        (At_Row.Label.X, Text_Y, At_Row.Label.Width, Line_Height, Localized (Label_Key), Text_Color, Fit => True);
      Guikit.Widgets.Draw_Number_Stepper
        (Result.Overlay_Rectangles, Result.Overlay_Text, Layout.Width, Layout.Height,
         Box_Y           => At_Row.Value.Y,
         Box_Height      => At_Row.Value.Height,
         Text_Y          => Text_Y,
         Text_Height     => Line_Height,
         Value_X         => At_Row.Value.X,
         Value_Width     => At_Row.Value.Width,
         Value_Text      =>
           Guikit.Widgets.Fitted_Text
             (Value,
              Natural'Max (1, (At_Row.Value.Width - Natural'Min
                                 (At_Row.Value.Width, 2 * Guikit.Layout.Field_Padding (Line_Height)))
                              / Guikit.Layout.Caret_Advance_Width (Line_Height))),
         Down_X          => At_Row.Back.X,
         Up_X            => At_Row.Forward.X,
         Button_Width    => At_Row.Back.Width,
         Decrement_Label => To_Unbounded_String (Back),
         Increment_Label => To_Unbounded_String (Forward));
      if Dialog.Row = Row then
         Guikit.Widgets.Draw_Focus_Ring
           (Result.Overlay_Rectangles, Layout.Width, Layout.Height,
            At_Row.Value.X, At_Row.Value.Y, At_Row.Value.Width, At_Row.Value.Height);
      end if;
      Add_Accessibility_Node
        (Role_Static_Text, At_Row.Value.X, At_Row.Value.Y, At_Row.Value.Width, At_Row.Value.Height,
         Localized (Label_Key), Value, Selected => Dialog.Row = Row);
      Add_Accessibility_Node
        (Role_Button, At_Row.Back.X, At_Row.Back.Y, At_Row.Back.Width, At_Row.Back.Height,
         Localized (Label_Key) & " " & Back);
      Add_Accessibility_Node
        (Role_Button, At_Row.Forward.X, At_Row.Forward.Y, At_Row.Forward.Width, At_Row.Forward.Height,
         Localized (Label_Key) & " " & Forward);
   end Draw_Row;

   --  How many pages, or why it cannot be printed.
   function Pages_Text return UString is
     (if not Dialog.Ready then Localized ("print.counting")
      elsif Dialog.Pages.Outcome = Print_Too_Long then Localized ("print.too_long")
      elsif Dialog.Pages.Outcome /= Print_Accepted then Localized ("print.unreadable")
      elsif Dialog.Job.Printer = Null_Unbounded_String then Localized ("print.no_printer")
      else To_Unbounded_String
             (Files.Localization.Text ("print.pages", "count", Digits_Text (Dialog.Pages.Pages))));
begin
   Draw_Titled_Panel
     (Place.X, Place.Y, Place.Width, Place.Height, Place.Title_X, Place.Title_Y, Place.Title_W, Place.Close_Button,
      Title => Localized ("print.title"), Name => Localized ("print.title"), Description => Name);
   if Place.Name.Height > 0 then
      Add_Overlay_Text (Place.Name.X, Place.Name.Y, Place.Name.Width, Line_Height, Name, Text_Color, Fit => True);
   end if;
   Draw_Row
     (Printer_Row, "print.printer",
      (if Dialog.Ready and then Dialog.Job.Printer = Null_Unbounded_String then To_Unbounded_String ("-")
       else Dialog.Job.Printer),
      "<", ">");
   Draw_Row (Copies_Row, "print.copies", To_Unbounded_String (Digits_Text (Dialog.Job.Copies)), "-", "+");
   Draw_Row
     (Sides_Row, "print.sides",
      Localized (if Dialog.Job.Two_Sided then "print.sides.two" else "print.sides.one"), "<", ">");
   if Place.Pages.Height > 0 then
      Add_Overlay_Text
        (Place.Pages.X, Place.Pages.Y, Place.Pages.Width, Line_Height, Pages_Text,
         (if Dialog.Ready and then not Dialog.Can_Print then Error_Text_Color else Muted_Text_Color), Fit => True);
      Add_Accessibility_Node
        (Role_Static_Text, Place.Pages.X, Place.Pages.Y, Place.Pages.Width, Place.Pages.Height, Pages_Text);
   end if;
   Add_Text_Button
     (Place.Print.X, Place.Print.Y, Place.Print.Width, Place.Print.Height, "print.now", Enabled => Dialog.Can_Print);
   Add_Text_Button (Place.Cancel.X, Place.Cancel.Y, Place.Cancel.Width, Place.Cancel.Height, "print.cancel");
end Draw_Print_Dialog;

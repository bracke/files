with Files.Preference_Types;
with Files.Text_Basics;

separate (Files.Settings)
   function Scalar_Text
     (Settings : Settings_Model;
      Setting  : Scalar_Setting)
      return String
   is
      Column : constant Files.Preference_Types.Optional_Detail_Column := Scalar_Table (Setting).Column;

      function Order_Text return String is
         Order_Value : Unbounded_String := Null_Unbounded_String;
      begin
         for Slot in Settings.Column_Order'Range loop
            if Slot > Settings.Column_Order'First then
               Append (Order_Value, ",");
            end if;
            Append (Order_Value, Detail_Column_Order_Token (Settings.Column_Order (Slot)));
         end loop;
         return To_String (Order_Value);
      end Order_Text;
   begin
      case Setting is
         when Default_View_Mode_Setting =>
            return View_Mode_Name (Settings.Default_View);
         when Show_Hidden_Files_Setting =>
            return Boolean_Name (Settings.Show_Hidden_Files);
         when Show_File_Extensions_Setting =>
            return Boolean_Name (Settings.Show_File_Extensions);
         when Show_Used_Space_Setting =>
            return Boolean_Name (Settings.Show_Used_Space);
         when Show_Space_Bar_Setting =>
            return Boolean_Name (Settings.Show_Space_Bar);
         when Show_Item_Totals_Setting =>
            return Boolean_Name (Settings.Show_Item_Totals);
         when Sort_Field_Setting =>
            return Sort_Field_Name (Settings.Sort_Field_Value);
         when Sort_Ascending_Setting =>
            return Boolean_Name (Settings.Sort_Ascending);
         when Theme_Setting =>
            return Theme_Name (Settings.Theme);
         when Syntax_Theme_Setting =>
            return Syntax_Theme_Name (Settings.Syntax_Theme);
         when Icon_Theme_Setting =>
            return Files.Icon_Themes.Image (Settings.Icon_Theme);
         when Font_Choice_Setting =>
            return To_String (Settings.Font_Path);
         when Font_Pixel_Size_Setting =>
            return Files.Text_Basics.Natural_Text (Settings.Font_Pixel_Size);
         when Trash_Days_Setting =>
            return Files.Text_Basics.Natural_Text (Settings.Trash_Days);
         when Info_Pane_Open_Setting =>
            return Boolean_Name (Settings.Info_Pane_Open);
         when Use_System_Default_Opener_Setting =>
            return Boolean_Name (Settings.Use_System_Default_Opener);
         when Check_Copies_Setting =>
            return Boolean_Name (Settings.Check_Copies);
         when Group_By_Setting =>
            return Group_Mode_Name (Settings.Group_By);
         when Detail_Column_Order_Setting =>
            return Order_Text;
         when Detail_Column_Modified_Setting
            | Detail_Column_Size_Setting
            | Detail_Column_Filetype_Setting
            | Detail_Column_Created_Setting
            | Detail_Column_Permissions_Setting
            | Detail_Column_Dimensions_Setting
            | Detail_Column_Length_Setting
            | Detail_Column_Artist_Setting
            | Detail_Column_Taken_Setting =>
            return Boolean_Name (Settings.Column_Visible (Column));
         when Detail_Column_Width_Modified_Setting
            | Detail_Column_Width_Size_Setting
            | Detail_Column_Width_Filetype_Setting
            | Detail_Column_Width_Created_Setting
            | Detail_Column_Width_Permissions_Setting
            | Detail_Column_Width_Dimensions_Setting
            | Detail_Column_Width_Length_Setting
            | Detail_Column_Width_Artist_Setting
            | Detail_Column_Width_Taken_Setting =>
            return Files.Text_Basics.Natural_Text (Settings.Column_Widths (Column));
         when Icon_Zoom_Small_Icons_Setting =>
            return Files.Text_Basics.Natural_Text (Settings.Icon_Zoom (Files.Preference_Types.Small_Icons));
         when Icon_Zoom_Large_Icons_Setting =>
            return Files.Text_Basics.Natural_Text (Settings.Icon_Zoom (Files.Preference_Types.Large_Icons));
         when Icon_Zoom_Details_Setting =>
            return Files.Text_Basics.Natural_Text (Settings.Icon_Zoom (Files.Preference_Types.Details));
         when Window_Width_Setting =>
            return Files.Text_Basics.Natural_Text (Settings.Window_Width);
         when Window_Height_Setting =>
            return Files.Text_Basics.Natural_Text (Settings.Window_Height);
      end case;
   end Scalar_Text;

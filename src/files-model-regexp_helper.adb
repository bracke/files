with Files.Model.Support;
with Files.UI_Types;

package body Files.Model.Regexp_Helper is

   use Ada.Strings.Unbounded;
   use Files.Model.Support;

   procedure Open (Model : in out Window_Model; Draft : Guikit.Regexp_Builder.Draft) is
   begin
      Touch_Header (Model);
      Touch_Overlay (Model);
      Claim_Overlay_Input (Model);
      Clear_Edit_State (Model);
      Model.Regexp_Helper := (Open => True, Draft => Draft, others => <>);
      Model.Focus_Value := Files.UI_Types.Focus_Regexp_Helper;
   end Open;

   procedure Close (Model : in out Window_Model) renames Files.Model.Support.Close_Regexp_Helper;

   function Is_Open (Model : Window_Model) return Boolean is (Model.Regexp_Helper.Open);

   function Draft_Of (Model : Window_Model) return Guikit.Regexp_Builder.Draft is (Model.Regexp_Helper.Draft);

   procedure Set_Draft (Model : in out Window_Model; Draft : Guikit.Regexp_Builder.Draft) is
   begin
      Touch_Overlay (Model);
      Model.Regexp_Helper.Draft := Draft;
      Model.Regexp_Helper.Listed := False;
   end Set_Draft;

   function Is_Listed (Model : Window_Model) return Boolean is
     (Model.Regexp_Helper.Listed and then Model.Regexp_Helper.Listed_Revision = Model.Listing_Revision_Value);

   procedure List (Model : in out Window_Model; Rows : Guikit.Row_Form.Row_Vectors.Vector) is
   begin
      Guikit.Row_Form.Set_Rows (Model.Regexp_Helper.Form, Rows);
      Model.Regexp_Helper.Listed := True;
      Model.Regexp_Helper.Listed_Revision := Model.Listing_Revision_Value;
   end List;

   function Tried_On (Model : Window_Model) return Guikit.Regexp_Builder.Samples is
      Result : Guikit.Regexp_Builder.Samples;

      function Is_Full return Boolean is
        (Natural (Result.Texts.Length) >= Guikit.Regexp_Builder.Most_Samples);

      procedure Add (Line : UString) is
      begin
         if not Is_Full and then Length (Line) > 0 then
            Result.Texts.Append (Line);
         end if;
      end Add;

      --  A document's page, line by line.
      procedure Add_Page (Text : String) is
         First : Positive := Text'First;
      begin
         for Index in Text'Range loop
            exit when Is_Full;
            if Text (Index) = ASCII.LF then
               Add (To_Unbounded_String (Text (First .. Index - 1)));
               First := Index + 1;
            end if;
         end loop;
         Add (To_Unbounded_String (Text (First .. Text'Last)));
      end Add_Page;
   begin
      Result.Are_Lines := Model.Preview_Window;
      if not Model.Preview_Window then
         for Item of Model.Items loop
            Add (Item.Name);
            exit when Is_Full;
         end loop;
      elsif not Model.Quick_Look.Content.Document then
         for Index in 1 .. Model.Quick_Look.Content.Text_Lines.Length loop
            Add (Model.Quick_Look.Content.Text_Lines (Index));
            exit when Is_Full;
         end loop;
      elsif Model.Quick_Look.Text.Is_Empty then
         Add_Page (To_String (Model.Quick_Look.Page_Text.Text));
      else
         for Page of Model.Quick_Look.Text loop
            Add_Page (To_String (Page.Text));
            exit when Is_Full;
         end loop;
      end if;
      return Result;
   end Tried_On;

   procedure Focus_On (Model : in out Window_Model; Key : String) is
   begin
      Touch_Overlay (Model);
      Guikit.Row_Form.Focus_On (Model.Regexp_Helper.Form, Key);
   end Focus_On;

   function In_Text (Model : Window_Model) return Boolean is
     (Is_Open (Model) and then Guikit.Row_Form.In_Text (Model.Regexp_Helper.Form));

   function List_Is_Open (Model : Window_Model) return Boolean is
     (Is_Open (Model) and then Guikit.Row_Form.List_Is_Open (Model.Regexp_Helper.Form));

   procedure Close_List (Model : in out Window_Model) is
   begin
      Touch_Overlay (Model);
      Guikit.Row_Form.Close_List (Model.Regexp_Helper.Form);
   end Close_List;

   procedure Type_In_List (Model : in out Window_Model; Text : String) is
   begin
      Touch_Overlay (Model);
      Guikit.Row_Form.Type_In_List (Model.Regexp_Helper.Form, Text);
   end Type_In_List;

   procedure Set_Text (Model : in out Window_Model; Text : String) is
   begin
      Touch_Overlay (Model);
      Guikit.Row_Form.Set_Text (Model.Regexp_Helper.Form, Text);
   end Set_Text;

   function Handle_Key
     (Model     : in out Window_Model;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean is
   begin
      Touch_Overlay (Model);
      return Guikit.Row_Form.Handle_Key (Model.Regexp_Helper.Form, Key, Modifiers);
   end Handle_Key;

   function Press_Scrollbar (Model : in out Window_Model; X, Y : Integer) return Boolean is
   begin
      return Taken : Boolean do
         Guikit.Row_Form.Press_Scrollbar (Model.Regexp_Helper.Form, X, Y, Taken);
         if Taken then
            Touch_Overlay (Model);
         end if;
      end return;
   end Press_Scrollbar;

   procedure Drag_Scrollbar (Model : in out Window_Model; Y : Integer) is
   begin
      Touch_Overlay (Model);
      Guikit.Row_Form.Drag_Scrollbar (Model.Regexp_Helper.Form, Y);
   end Drag_Scrollbar;

   function Click (Model : in out Window_Model; X, Y : Integer) return Boolean is
   begin
      Touch_Overlay (Model);
      return Guikit.Row_Form.Click (Model.Regexp_Helper.Form, X, Y);
   end Click;

   procedure Scroll (Model : in out Window_Model; Rows : Integer) is
   begin
      Touch_Overlay (Model);
      Guikit.Row_Form.Scroll (Model.Regexp_Helper.Form, Rows);
   end Scroll;

   function Take_Change (Model : in out Window_Model) return Guikit.Row_Form.Change is
     (Guikit.Row_Form.Take_Change (Model.Regexp_Helper.Form));

   procedure With_Form
     (Model : in out Window_Model;
      Draw  : not null access procedure (Form : in out Guikit.Row_Form.Form)) is
   begin
      Draw (Model.Regexp_Helper.Form);
   end With_Form;

end Files.Model.Regexp_Helper;

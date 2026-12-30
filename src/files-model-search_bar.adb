with Files.Model.Support;
with Files.UI_Types;

package body Files.Model.Search_Bar is

   use type Files.UI_Types.Focus_Target;

   procedure Toggle (Model : in out Window_Model) is
   begin
      Support.Touch_Header (Model);
      if Model.Search_Bar.Open then
         Model.Search_Bar := (others => <>);
         if Model.Focus_Value = Files.UI_Types.Focus_Filter_Input then
            Cancel_Focus_Or_Edit (Model);
         end if;
      else
         Model.Search_Bar := (Open => True, others => <>);
         Focus_Filter_Input (Model);
      end if;
   end Toggle;

   procedure Show (Model : in out Window_Model) is
   begin
      if not Model.Search_Bar.Open then
         Support.Touch_Header (Model);
         Model.Search_Bar := (Open => True, others => <>);
      end if;
   end Show;

   function Is_Open (Model : Window_Model) return Boolean is (Model.Search_Bar.Open);

   function Escape_Closes (Model : Window_Model) return Boolean is
     (Model.Search_Bar.Open
      and then Model.Focus_Value in Files.UI_Types.Focus_None | Files.UI_Types.Focus_Filter_Input
      and then not Model.Rename.Active
      and then not Model.Temporary.Active);

   procedure Give_Keyboard (Model : in out Window_Model; Which : Files.Search_Bar.Control) is
   begin
      if Model.Search_Bar.Open then
         Support.Touch_Header (Model);
         Model.Search_Bar.Keyboard := True;
         Model.Tree_Panel.Keyboard := False;
         Model.Search_Bar.Focused := Which;
      end if;
   end Give_Keyboard;

   procedure Take_Keyboard (Model : in out Window_Model) is
   begin
      if Model.Search_Bar.Keyboard then
         Support.Touch_Header (Model);
         Model.Search_Bar.Keyboard := False;
      end if;
   end Take_Keyboard;

   function Has_Keyboard (Model : Window_Model) return Boolean is
     (Model.Search_Bar.Open and then Model.Search_Bar.Keyboard
      and then Model.Focus_Value = Files.UI_Types.Focus_None);

   function Focused (Model : Window_Model) return Files.Search_Bar.Control is (Model.Search_Bar.Focused);

   procedure Open_Menu (Model : in out Window_Model; Which : Files.Search_Bar.Menu) is
   begin
      if not Model.Search_Bar.Open then
         return;
      end if;
      Support.Touch_Header (Model);
      Support.Claim_Overlay_Input (Model);
      Model.Search_Bar.Menu_Open := True;
      Model.Search_Bar.Menu := Which;
      Model.Search_Bar.Highlight := Files.Search_Bar.Chosen (Model.Search_Choices, Which);
   end Open_Menu;

   procedure Close_Menu (Model : in out Window_Model) renames Support.Close_Search_Menu;

   function Menu_Is_Open (Model : Window_Model) return Boolean is (Model.Search_Bar.Menu_Open);

   function Menu_Of (Model : Window_Model) return Files.Search_Bar.Menu is (Model.Search_Bar.Menu);

   function Highlight (Model : Window_Model) return Positive is (Model.Search_Bar.Highlight);

   procedure Move_Highlight (Model : in out Window_Model; Delta_Value : Integer) is
   begin
      Support.Touch_Header (Model);
      Model.Search_Bar.Highlight :=
        Integer'Max
          (1, Integer'Min (Files.Search_Bar.Option_Count (Model.Search_Bar.Menu),
                           Model.Search_Bar.Highlight + Delta_Value));
   end Move_Highlight;

end Files.Model.Search_Bar;

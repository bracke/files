with Files.Model.Support;

package body Files.Model.Context_Menu is

   use Files.Model.Support;

   procedure Open
     (Model  : in out Window_Model;
      X      : Natural;
      Y      : Natural;
      Target : Context_Menu_Target) is
   begin
      Touch_Header (Model);
      Claim_Overlay_Input (Model);
      --  No keyboard highlight until the user arrows; a mouse-opened menu shows
      --  none pre-selected.
      Model.Context_Menu :=
        (Open => True, X => X, Y => Y, Target => Target, Highlight => 0);
   end Open;

   procedure Close
     (Model : in out Window_Model)
     renames Files.Model.Support.Close_Context_Menu;

   function Is_Open
     (Model : Window_Model)
      return Boolean is
     (Model.Context_Menu.Open);

   function X
     (Model : Window_Model)
      return Natural is
     (Model.Context_Menu.X);

   function Y
     (Model : Window_Model)
      return Natural is
     (Model.Context_Menu.Y);

   function Target_Of
     (Model : Window_Model)
      return Context_Menu_Target is
     (Model.Context_Menu.Target);

   procedure Move_Highlight
     (Model      : in out Window_Model;
      Selectable : Row_Flags;
      Step       : Integer)
   is
      Direction : constant Integer := (if Step < 0 then -1 else 1);
      Index     : Integer :=
        (if Model.Context_Menu.Highlight in Selectable'Range then Model.Context_Menu.Highlight
         elsif Direction > 0 then Selectable'First - 1
         else Selectable'Last + 1);
      Target    : Natural := Model.Context_Menu.Highlight;
      Left      : Natural := Natural (abs Step);
   begin
      while Left > 0 loop
         Index := Index + Direction;
         exit when Index not in Selectable'Range;
         if Selectable (Index) then
            Target := Index;
            Left := Left - 1;
         end if;
      end loop;
      if Target /= Model.Context_Menu.Highlight then
         Touch_Header (Model);
         Model.Context_Menu.Highlight := Target;
      end if;
   end Move_Highlight;

   function Highlight
     (Model : Window_Model)
      return Natural is
     (Model.Context_Menu.Highlight);

end Files.Model.Context_Menu;

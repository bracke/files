with Ada.Strings.Unbounded;
with Files.Model.Support;

package body Files.Model.Tabs is

   procedure Set_Other_Pane (Model : in out Window_Model; Split : Boolean; Other : String) is
   begin
      Model.Split_Value := Split;
      if Ada.Strings.Unbounded.To_String (Model.Other_Pane_Value) /= Other then
         Model.Other_Pane_Value := Ada.Strings.Unbounded.To_Unbounded_String (Other);
      end if;
   end Set_Other_Pane;

   function Other_Pane (Model : Window_Model) return String is
     (Ada.Strings.Unbounded.To_String (Model.Other_Pane_Value));

   procedure Ask (Model : in out Window_Model; Wanted : Request) is
   begin
      Model.Window_Request_Kind := Request_Kind'Pos (Wanted.Kind);
      Model.Window_Request_Path := Wanted.Path;
      Model.Window_Request_Tab := Wanted.Tab;
      Model.Window_Request_To := Wanted.To;
      Model.Window_Request_X := Wanted.X;
      Model.Window_Request_Y := Wanted.Y;
   end Ask;

   function Take_Request (Model : in out Window_Model) return Request is
      Taken : constant Request :=
        (Kind => Request_Kind'Val (Model.Window_Request_Kind),
         Path => Model.Window_Request_Path,
         Tab  => Model.Window_Request_Tab,
         To   => Model.Window_Request_To,
         X    => Model.Window_Request_X,
         Y    => Model.Window_Request_Y);
   begin
      Model.Window_Request_Kind := Request_Kind'Pos (No_Request);
      Model.Window_Request_Path := Ada.Strings.Unbounded.Null_Unbounded_String;
      Model.Window_Request_Tab := 0;
      Model.Window_Request_To := 0;
      Model.Window_Request_X := 0;
      Model.Window_Request_Y := 0;
      return Taken;
   end Take_Request;

   procedure Set_Tabs
     (Model  : in out Window_Model;
      Paths  : Files.Types.String_Vectors.Vector;
      Active : Positive;
      First  : Positive := 1;
      Can_Reopen : Boolean := False)
   is
      use type Files.Types.String_Vectors.Vector;
      Shown  : constant Files.Types.String_Vectors.Vector :=
        (if Natural (Paths.Length) > 1 then Paths else Files.Types.String_Vectors.Empty_Vector);
      At_Tab : constant Natural := (if Shown.Is_Empty then 0 else Active);
   begin
      if Shown /= Model.Tab_Paths or else At_Tab /= Model.Active_Tab_Value or else First /= Model.First_Tab_Value then
         Model.Tab_Paths := Shown;
         Model.Tab_Names.Clear;
         for Path of Shown loop
            Model.Tab_Names.Append
              (Ada.Strings.Unbounded.To_Unbounded_String (Name_For (Ada.Strings.Unbounded.To_String (Path))));
         end loop;
         Model.Active_Tab_Value := At_Tab;
         Model.First_Tab_Value := First;
         Files.Model.Support.Touch_Header (Model);
      end if;
      if Can_Reopen /= Model.Can_Reopen_Tab_Value then
         Model.Can_Reopen_Tab_Value := Can_Reopen;
         Files.Model.Support.Touch_Header (Model);
      end if;
   end Set_Tabs;

   procedure Set_Drag (Model : in out Window_Model; Target : Natural; Window : Boolean) is
   begin
      if Target /= Model.Tab_Drag_Target_Value or else Window /= Model.Tab_Drag_Window_Value then
         Model.Tab_Drag_Target_Value := Target;
         Model.Tab_Drag_Window_Value := Window;
         Files.Model.Support.Touch_Header (Model);
      end if;
   end Set_Drag;

   function Count (Model : Window_Model) return Positive is
     (Positive'Max (1, Natural (Model.Tab_Names.Length)));

   function Name_For (Path : String) return String is
      Last : Natural := Path'Last;
   begin
      --  A separator at the end is not part of the name.
      while Last > Path'First and then Path (Last) in '/' | '\' loop
         Last := Last - 1;
      end loop;
      for Index in reverse Path'First .. Last loop
         if Path (Index) in '/' | '\' then
            return (if Index = Last then Path else Path (Index + 1 .. Last));
         end if;
      end loop;
      return Path;
   end Name_For;

end Files.Model.Tabs;

with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.Text_Basics;

package body Files.Settings.Own_Commands is

   use Ada.Strings.Unbounded;

   Between : constant String := " = ";

   function Typed (Text : String) return Own_Command is
      Whole : constant String := Files.Text_Basics.Trim_Blanks (Text);
      Sign  : constant Natural := Ada.Strings.Fixed.Index (Whole, Between);
   begin
      if Sign > Whole'First then
         return
           (Name => To_Unbounded_String (Files.Text_Basics.Trim_Blanks (Whole (Whole'First .. Sign - 1))),
            Line =>
              To_Unbounded_String
                (Files.Text_Basics.Trim_Blanks (Whole (Sign + Between'Length .. Whole'Last))));
      end if;
      return (Name | Line => To_Unbounded_String (Whole));
   end Typed;

   function Exec_Of (Line : String; Separator : Character) return String is
      Result : Unbounded_String;
   begin
      for Item of Line loop
         Append (Result, Item);
         if Item = '\' and then Separator = '\' then
            Append (Result, Item);
         end if;
      end loop;
      return To_String (Result);
   end Exec_Of;

   function Is_Valid (Item : Own_Command) return Boolean is
     (Persistent_Path_Is_Valid (To_String (Item.Name)) and then Persistent_Path_Is_Valid (To_String (Item.Line)));

   function Index_Of (Settings : Settings_Model; Name : String) return Natural is
   begin
      for Index in 1 .. Settings.Commands.Last_Index loop
         if Settings.Commands (Index).Name = Name then
            return Index;
         end if;
      end loop;
      return 0;
   end Index_Of;

   procedure Keep (Settings : in out Settings_Model; Item : Own_Command) is
      Index : constant Natural := Index_Of (Settings, To_String (Item.Name));
   begin
      if not Is_Valid (Item) then
         return;
      elsif Index > 0 then
         Settings.Commands (Index) := Item;
      else
         Settings.Commands.Append (Item);
      end if;
   end Keep;

   procedure Forget (Settings : in out Settings_Model; Name : String) is
      Index : constant Natural := Index_Of (Settings, Name);
   begin
      if Index > 0 then
         Settings.Commands.Delete (Positive (Index));
      end if;
   end Forget;

end Files.Settings.Own_Commands;

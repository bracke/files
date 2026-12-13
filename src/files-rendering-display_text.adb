with Ada.Strings.Unbounded;

with Files.Localization;

package body Files.Rendering.Display_Text is
   use Ada.Strings.Unbounded;

   function Permission_Text
     (Permissions : String;
      Inline      : Boolean := False)
      return String
   is
      Result : Unbounded_String;

      --  Stack the parts one per line by default; Inline joins them by the
      --  locale's list pattern so a whole item fits on one row (coalesced view).
      procedure Append_Part (Key : String) is
         Part : constant String := Files.Localization.Text (Key);
      begin
         if Length (Result) = 0 then
            Append (Result, Part);
         elsif Inline then
            Result :=
              To_Unbounded_String
                (Files.Localization.Joined ("info.permissions.join", To_String (Result), Part));
         else
            Append (Result, ASCII.LF & Part);
         end if;
      end Append_Part;
   begin
      if Permissions'Length < 3 then
         return Permissions;
      end if;

      if Permissions (Permissions'First) = 'r' then
         Append_Part ("info.permissions.readable");
      end if;
      if Permissions (Permissions'First + 1) = 'w' then
         Append_Part ("info.permissions.writable");
      end if;
      if Permissions (Permissions'First + 2) = 'x' then
         Append_Part ("info.permissions.executable");
      end if;

      if Length (Result) = 0 then
         return Files.Localization.Text ("info.permissions.none");
      end if;

      return To_String (Result);
   end Permission_Text;

end Files.Rendering.Display_Text;

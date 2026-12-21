with Files.Controller;
with Files.Known_Servers;
with Files.Model.Network;
separate (Files.Application.Windows)
procedure Poll_Network_Place (Runtime : in out Runtime_Window) is
   Settings_Path : constant String := Ada.Strings.Unbounded.To_String (Runtime.Settings_Path);
   Address       : constant String := Files.Model.Network.Reached_Address (Runtime.Model);
begin
   if Address /= "" then
      Files.Known_Servers.Remember (Settings_Path, Address);
      Files.Controller.Open_Reached_Server (Runtime.Model, Runtime.Settings);
   end if;
   if Files.Model.Network.Known_Servers_Stale (Runtime.Model) then
      Files.Controller.Show_Known_Servers (Runtime.Model, Files.Known_Servers.Load (Settings_Path));
   end if;
end Poll_Network_Place;

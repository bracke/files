with Files.Model.Support;
with Files.Prompts;

package body Files.Model.Network is

   use Files.Model.Support;
   use Ada.Strings.Unbounded;

   procedure Request_Connection (Model : in out Window_Model; Address : String) is
   begin
      Touch_Header (Model);
      Model.Connection_Address := To_Unbounded_String (Address);
      Model.Connection_Status := Connection_Wanted;
      Model.Connection_Folder := Null_Unbounded_String;
      Note_Launch (Model, Files.Prompts.Without_Password (Address));
   end Request_Connection;

   function Connection_Wanted (Model : Window_Model) return String is
     (if Model.Connection_Status = Connection_Wanted then To_String (Model.Connection_Address) else "");

   procedure Set_Connection
     (Model   : in out Window_Model;
      Address : String;
      Reached : Boolean;
      Folder  : String;
      Detail  : String)
   is
      Shown : constant String := Files.Prompts.Without_Password (Address);
      Said  : constant String := Files.Prompts.Without_Password_In (Detail, Address);
   begin
      if Model.Connection_Status /= Connection_Wanted or else To_String (Model.Connection_Address) /= Address then
         return;
      end if;
      Touch_Header (Model);
      if Reached then
         Model.Connection_Status := Connection_Reached;
         Model.Connection_Folder := To_Unbounded_String (Folder);
      else
         Model.Connection_Status := Connection_None;
         Set_Error (Model, "error.connect_server", (if Said = "" then Shown else Shown & " (" & Said & ")"));
      end if;
   end Set_Connection;

   function Reached_Folder (Model : Window_Model) return String is
     (if Model.Connection_Status = Connection_Reached then To_String (Model.Connection_Folder) else "");

   function Reached_Address (Model : Window_Model) return String is
     (if Model.Connection_Status = Connection_Reached then To_String (Model.Connection_Address) else "");

   procedure Clear_Connection (Model : in out Window_Model) is
   begin
      Model.Connection_Status := Connection_None;
      Model.Connection_Folder := Null_Unbounded_String;
   end Clear_Connection;

   function Known_Servers (Model : Window_Model) return Files.Types.String_Vectors.Vector is
     (Model.Known_Servers_Value);

   function Known_Servers_Stale (Model : Window_Model) return Boolean is (Model.Known_Servers_Stale);

   procedure Set_Known_Servers (Model : in out Window_Model; Servers : Files.Types.String_Vectors.Vector) is
   begin
      Touch_Header (Model);
      Model.Known_Servers_Value := Servers;
      Model.Known_Servers_Stale := False;
   end Set_Known_Servers;

   procedure Mark_Known_Servers_Stale (Model : in out Window_Model) is
   begin
      Model.Known_Servers_Stale := True;
   end Mark_Known_Servers_Stale;

end Files.Model.Network;

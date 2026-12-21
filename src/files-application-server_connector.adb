with Files.Application.Background_Slots;

package body Files.Application.Server_Connector is

   --  A request is its address alone.
   type No_Parameters is null record;

   function Reach (Address : String; Arguments : No_Parameters) return Connection is
      pragma Unreferenced (Arguments);
      Result : Connection;
   begin
      Result.Status := Hostkit.Network_Places.Connect (Address, Result.Folder, Result.Detail);
      return Result;
   end Reach;

   function Unreached return Connection is ((others => <>));

   --  Every answer is handed out once: the model records it.
   function Always (Value : Connection) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Connector is new Files.Application.Background_Slots
     (Parameters  => No_Parameters,
      Result      => Connection,
      Work        => Reach,
      Failed      => Unreached,
      Handed_Once => Always);

   procedure Request (Owner : Window_Key; Address : String) is
   begin
      Connector.Request (Owner, Address, (null record));
   end Request;

   procedure Take
     (Owner   : Window_Key;
      Address : String;
      Value   : out Connection;
      Ready   : out Boolean;
      Asked   : out Boolean) is
   begin
      Connector.Take (Owner, Address, (null record), Value, Ready, Asked);
   end Take;

   procedure Release (Owner : Window_Key) is
   begin
      Connector.Release (Owner);
   end Release;

end Files.Application.Server_Connector;

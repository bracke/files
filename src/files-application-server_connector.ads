with Hostkit.Network_Places;

with Files.Types;

--  Connect to Server's work, off the user interface's thread: the host may
--  show a password dialog and wait on it (Hostkit.Network_Places.Connect).
--  A request is keyed by the window that asked and the address.
package Files.Application.Server_Connector is

   --  What became of reaching an address.
   type Connection is record
      Status : Hostkit.Network_Places.Connect_Status := Hostkit.Network_Places.Failed;
      Folder : Files.Types.UString;
      Detail : Files.Types.UString;
   end record;

   --  Start reaching Address for Owner, unless it is already under way.
   --
   --  @param Owner The window that asked.
   --  @param Address The server's address.
   procedure Request (Owner : Window_Key; Address : String);

   --  What became of Owner's request for Address, once.
   --
   --  @param Owner The window that asked.
   --  @param Address The server's address.
   --  @param Value What became of it, when Ready.
   --  @param Ready Whether it is done.
   --  @param Asked Whether it was asked for at all.
   procedure Take
     (Owner   : Window_Key;
      Address : String;
      Value   : out Connection;
      Ready   : out Boolean;
      Asked   : out Boolean);

   --  Drop what Owner asked for: its window closed.
   --
   --  @param Owner The window.
   procedure Release (Owner : Window_Key);

end Files.Application.Server_Connector;

--  Connect to Server's state: the address asked for, the folder it was
--  reached at, and the servers connected to before. Reaching it is the
--  window's (Files.Application.Server_Connector); opening the folder and
--  remembering the server are the controller's.
package Files.Model.Network is

   --  Ask for Address to be reached: the window starts it off the user
   --  interface's thread, and the bottom bar says it is being opened.
   --
   --  @param Model Model to update.
   --  @param Address The server's address (Files.Prompts.Server_Address).
   procedure Request_Connection (Model : in out Window_Model; Address : String);

   --  @param Model Model to inspect.
   --  @return The address being reached, or "" when none is.
   function Connection_Wanted (Model : Window_Model) return String;

   --  Install what became of reaching Address: reached, its folder is
   --  waiting to be opened; not, the error line says so.
   --
   --  @param Model Model to update.
   --  @param Address The address it answers; another, it is dropped.
   --  @param Reached Whether the host reached it.
   --  @param Folder The local folder it was reached at.
   --  @param Detail What the host said when it did not.
   procedure Set_Connection
     (Model   : in out Window_Model;
      Address : String;
      Reached : Boolean;
      Folder  : String;
      Detail  : String);

   --  @param Model Model to inspect.
   --  @return The folder a server was reached at, waiting to be opened; "".
   function Reached_Folder (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return The address the waiting folder was reached from, or "".
   function Reached_Address (Model : Window_Model) return String;

   --  The reached folder is opened: nothing waits any more.
   --
   --  @param Model Model to update.
   procedure Clear_Connection (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return The servers connected to before, freshest first.
   function Known_Servers (Model : Window_Model) return Files.Types.String_Vectors.Vector;

   --  @param Model Model to inspect.
   --  @return Whether the known servers must be read again.
   function Known_Servers_Stale (Model : Window_Model) return Boolean;

   --  Install the servers read.
   --
   --  @param Model Model to update.
   --  @param Servers Freshest first.
   procedure Set_Known_Servers (Model : in out Window_Model; Servers : Files.Types.String_Vectors.Vector);

   --  Ask for the known servers to be read again (another window may have
   --  added one).
   --
   --  @param Model Model to update.
   procedure Mark_Known_Servers_Stale (Model : in out Window_Model);

end Files.Model.Network;

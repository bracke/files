with Files.Types;

--  The servers Connect to Server reached, kept beside the settings file
--  (servers.conf): one address a line, freshest first, at most Kept.
package Files.Known_Servers is

   --  How many are kept.
   Kept : constant := 10;

   --  @param Settings_Path The settings file the list sits beside; "" for
   --    none, which keeps nothing.
   --  @return The servers, freshest first; none when nothing is kept.
   function Load (Settings_Path : String) return Files.Types.String_Vectors.Vector;

   --  Put Address first, once, and keep at most Kept. A list that cannot be
   --  written is not kept, and nothing else is lost. A password in Address is
   --  never written (Files.Prompts.Without_Password), nor one in a list an
   --  earlier files wrote read back.
   --
   --  @param Settings_Path The settings file the list sits beside.
   --  @param Address The server's address.
   procedure Remember (Settings_Path : String; Address : String);

private

   --  @param Known The servers, freshest first.
   --  @param Address The one reached now.
   --  @return Address first, then Known without it, at most Kept.
   function With_First
     (Known   : Files.Types.String_Vectors.Vector;
      Address : String)
      return Files.Types.String_Vectors.Vector;

end Files.Known_Servers;

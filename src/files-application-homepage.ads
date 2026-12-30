--  Files' page on the web, which the menu of the program's icon offers.
package Files.Application.Homepage is

   --  What asks for it on the command line (Files Homepage's desktop entry,
   --  jump list and Dock menu entries).
   Option : constant String := "--homepage";

   --  Open the page in the host's default browser. Nothing is waited for.
   --
   --  @return Whether the host has an opener and it started.
   function Open return Boolean;

end Files.Application.Homepage;

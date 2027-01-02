--  Pages on the web, shown in the host's default browser.
package Files.Application.Web_Pages is

   --  Open a page. Nothing is waited for.
   --
   --  @param Address Its address, an https one.
   --  @return Whether the host has an opener and it started.
   function Open (Address : String) return Boolean;

end Files.Application.Web_Pages;

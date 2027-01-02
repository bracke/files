with Files.Application.Web_Pages;

package body Files.Application.Homepage is

   Address : constant String := "https://github.com/bracke/files";

   function Open return Boolean is (Files.Application.Web_Pages.Open (Address));

end Files.Application.Homepage;

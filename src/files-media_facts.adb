with Ada.Strings.Fixed;

package body Files.Media_Facts is

   function Is_Media (Filetype : String) return Boolean is
      function Starts (Family : String) return Boolean is
        (Filetype'Length > Family'Length
         and then Filetype (Filetype'First .. Filetype'First + Family'Length - 1) = Family);
   begin
      return Starts ("image/") or else Starts ("audio/") or else Starts ("video/");
   end Is_Media;

   function Has_Date (Item : Facts) return Boolean is
     (Ada.Calendar."/=" (Item.Taken, Files.Types.Unknown_Time));

   function Equals (Text : String) return Natural is (Ada.Strings.Fixed.Index (Text, "="));

   function Detail_Field (Text : String) return Sound_Field is
     (Sound_Field'Value (Text (Text'First .. Equals (Text) - 1)));

   function Detail_Value (Text : String) return String is (Text (Equals (Text) + 1 .. Text'Last));

end Files.Media_Facts;

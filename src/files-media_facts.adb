package body Files.Media_Facts is

   function Is_Media (Filetype : String) return Boolean is
      function Starts (Family : String) return Boolean is
        (Filetype'Length > Family'Length
         and then Filetype (Filetype'First .. Filetype'First + Family'Length - 1) = Family);
   begin
      return Starts ("image/") or else Starts ("audio/") or else Starts ("video/");
   end Is_Media;

end Files.Media_Facts;

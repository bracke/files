package body Files.Extra_Info is

   function Degrees_Text (Value : Integer) return String is
      Rounded : constant Natural := (abs Value + 5) / 10;
      Image   : constant String := Natural'Image (100_000 + Rounded mod 100_000);
      Whole   : constant String := Natural'Image (Rounded / 100_000);
   begin
      return
        (if Value < 0 and then Rounded > 0 then "-" else "")
        & Whole (Whole'First + 1 .. Whole'Last) & "." & Image (Image'First + 2 .. Image'Last);
   end Degrees_Text;

end Files.Extra_Info;

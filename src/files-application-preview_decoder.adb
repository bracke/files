with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;

package body Files.Application.Preview_Decoder is
   use Ada.Strings.Unbounded;

   --  What a decode depends on besides the path.
   type Decode_Request is record
      Stamp : Unbounded_String;
      Size  : Positive := 1;
   end record;

   function Decode (Path : String; Arguments : Decode_Request) return Files.Images.Decoded_Image is
     (Files.Images.Decode_Image_To_Pixels (Path, Arguments.Size));

   function Decoded (Image : Files.Images.Decoded_Image) return Boolean is (Image.Available);

   function No_Image return Files.Images.Decoded_Image is ((others => <>));

   package Decoder is new Files.Application.Background_Slots
     (Parameters  => Decode_Request,
      Result      => Files.Images.Decoded_Image,
      Work        => Decode,
      Failed      => No_Image,
      Handed_Once => Decoded);

   procedure Request (Owner : Window_Key; Path : String; Stamp : String; Size : Positive) is
   begin
      Decoder.Request (Owner, Path, (Stamp => To_Unbounded_String (Stamp), Size => Size));
   end Request;

   procedure Take
     (Owner : Window_Key;
      Path  : String;
      Stamp : String;
      Size  : Positive;
      Image : out Files.Images.Decoded_Image;
      Ready : out Boolean;
      Asked : out Boolean) is
   begin
      Decoder.Take (Owner, Path, (Stamp => To_Unbounded_String (Stamp), Size => Size), Image, Ready, Asked);
   end Take;

   procedure Release (Owner : Window_Key) is
   begin
      Decoder.Release (Owner);
   end Release;

end Files.Application.Preview_Decoder;

with Ada.Strings.Unbounded;

with Files.Application.Background_Slots;
with Files.Application.Web_Pages;
with Files.Extra_Info;
with Files.Images.Photo_Details;

with Hostkit.Desktop_Background;
with Hostkit.Sharing;

package body Files.Application.Handover_Runner is

   type Request_Parameters is record
      Serial : Natural := 0;
      What   : Files.UI_Types.Handover_Kind := Files.UI_Types.Handover_Kind'First;
      Paths  : Files.Types.String_Vectors.Vector;
   end record;

   --  Show on a map where the photo at Path was taken, as it says itself.
   function Show_Place (Path : String) return Boolean is
      Address : constant String := Files.Extra_Info.Map_Address (Files.Images.Photo_Details.Read (Path).Photo);
   begin
      return Address /= "" and then Files.Application.Web_Pages.Open (Address);
   end Show_Place;

   function Carry_Out (Path : String; Arguments : Request_Parameters) return Boolean is
      Paths : Hostkit.String_Vectors.Vector;
   begin
      for Given of Arguments.Paths loop
         Paths.Append (Given);
      end loop;
      return
        (case Arguments.What is
            when Files.UI_Types.Set_As_Background => Hostkit.Desktop_Background.Set (Path),
            when Files.UI_Types.Send_By_Mail      => Hostkit.Sharing.Mail (Paths),
            when Files.UI_Types.Send_By_Bluetooth => Hostkit.Sharing.Send_By_Bluetooth (Paths),
            when Files.UI_Types.Show_On_Map       => Show_Place (Path));
   end Carry_Out;

   function Not_Done return Boolean is (False);

   --  Every answer is handed out once: the model records it.
   function Always (Value : Boolean) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Runner is new Files.Application.Background_Slots
     (Parameters  => Request_Parameters,
      Result      => Boolean,
      Work        => Carry_Out,
      Failed      => Not_Done,
      Handed_Once => Always);

   procedure Poll
     (Owner  : Window_Key;
      Serial : Natural;
      What   : Files.UI_Types.Handover_Kind;
      Paths  : Files.Types.String_Vectors.Vector;
      Ready  : out Boolean;
      Done   : out Boolean)
   is
      First   : constant String := Ada.Strings.Unbounded.To_String (Paths.First_Element);
      Request : constant Request_Parameters := (Serial, What, Paths);
      Asked   : Boolean;
   begin
      Runner.Take (Owner, First, Request, Done, Ready, Asked);
      if not Asked then
         Runner.Request (Owner, First, Request);
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Runner.Release (Owner);
   end Release;

end Files.Application.Handover_Runner;

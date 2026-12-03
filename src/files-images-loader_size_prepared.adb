separate (Files.Images)
procedure Loader_Size_Prepared
  (Loader : System.Address;
   Width, Height : C_Int;
   Data : System.Address)
is
   Request : constant Request_Pointers.Object_Pointer := Request_Pointers.To_Pointer (Data);
   Target_Width, Target_Height : C_Int;
begin
   if Request = null or else Request.Limit <= 0 then
      return;
   end if;
   if not Within_Source_Bounds (Natural'Max (0, Integer (Width)), Natural'Max (0, Integer (Height))) then
      Request.Refused := 1;
      Loader_Set_Size (Loader, 0, 0);
      return;
   end if;
   --  Only ever scale down: an image already within the limit decodes at
   --  its own size rather than being blown up to it.
   if Width <= Request.Limit and then Height <= Request.Limit then
      return;
   end if;

   if Width >= Height then
      Target_Width := Request.Limit;
      Target_Height := C_Int'Max
        (1,
         C_Int
           (Long_Long_Integer (Height) * Long_Long_Integer (Request.Limit)
            / Long_Long_Integer (Width)));
   else
      Target_Height := Request.Limit;
      Target_Width := C_Int'Max
        (1,
         C_Int
           (Long_Long_Integer (Width) * Long_Long_Integer (Request.Limit)
            / Long_Long_Integer (Height)));
   end if;
   Loader_Set_Size (Loader, Target_Width, Target_Height);
exception
   --  Never let an Ada exception cross the C callback boundary.
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Images");
end Loader_Size_Prepared;

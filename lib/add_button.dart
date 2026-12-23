import 'design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_icon.dart';
import 'brand.dart';
import 'localization.dart';

class PaydayAddButton extends StatefulWidget{
 const PaydayAddButton({super.key,required this.onPressed,this.isOpen=false});
 final VoidCallback onPressed;
 final bool isOpen;
 @override State<PaydayAddButton> createState()=>_PaydayAddButtonState();
}
class _PaydayAddButtonState extends State<PaydayAddButton>{
 bool pressed=false;
 @override Widget build(BuildContext context)=>Semantics(button:true,label:tr(context,widget.isOpen?'Close':'Add transaction'),child:Tooltip(message:tr(context,widget.isOpen?'Close':'New transaction'),child:AnimatedScale(
  scale:pressed ? .96 : 1,duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:85),
  child:Material(color:pressed?PaydayColors.saffronPressed:paydaySaffron,
   shape:const CircleBorder(),clipBehavior:Clip.antiAlias,elevation:4,
   child:InkWell(customBorder:const CircleBorder(),
    splashColor:PaydayColors.emerald.withValues(alpha:.18),highlightColor:PaydayColors.emerald.withValues(alpha:.06),
    onHighlightChanged:(value){if(mounted)setState(()=>pressed=value);},
    onTap:(){HapticFeedback.selectionClick();widget.onPressed();},
    child:SizedBox(width:56,height:56,child:Center(child:AnimatedRotation(
     turns:widget.isOpen ? .125 : 0,duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:200),
     child:const PaydayAppIcon(Icons.add,size:24,color:PaydayColors.ink,accent:true)))))))));
}

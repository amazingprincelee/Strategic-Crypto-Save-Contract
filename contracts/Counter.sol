// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;


contract Counter {

   int public count;


   function increment() public {
      count += 1;
   }


   function decrement() public {
    count -= 1;
   }


   function getcount() public view returns(int) {
       return count;
   }





}
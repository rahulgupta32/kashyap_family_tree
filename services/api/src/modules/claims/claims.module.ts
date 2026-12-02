import { GenealogyModule } from '../genealogy/genealogy.module';
import { MemberDisputesService } from './member-disputes.service';
import { MemberDisputesController } from './member-disputes.controller';
import { Module } from '@nestjs/common';
import { ClaimsController } from './claims.controller';
import { ClaimsService } from './claims.service';
import { PersonInvitationsService } from './person-invitations.service';
import { PersonInvitationsController } from './person-invitations.controller';

@Module({
  imports: [GenealogyModule],
  controllers: [ClaimsController, MemberDisputesController, PersonInvitationsController],
  providers: [ClaimsService, MemberDisputesService, PersonInvitationsService],
  exports: [ClaimsService],
})
export class ClaimsModule {}

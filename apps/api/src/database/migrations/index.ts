import { InitialSchema1730000000000 } from './1730000000000-InitialSchema';
import { CommunityMembership1730100000000 } from './1730100000000-CommunityMembership';
import { PollsAndInteractions1730200000000 } from './1730200000000-PollsAndInteractions';
import { Phase4Through61730300000000 } from './1730300000000-Phase4Through6';
import { UserPreferences1730400000000 } from './1730400000000-UserPreferences';
import { DmsAndGroupRooms1730500000000 } from './1730500000000-DmsAndGroupRooms';
import { ChatReadPointers1730600000000 } from './1730600000000-ChatReadPointers';
import { RoomRequests1730700000000 } from './1730700000000-RoomRequests';
import { DeviceTokens1730800000000 } from './1730800000000-DeviceTokens';
import { Ads1730900000000 } from './1730900000000-Ads';
import { AdminTables1731000000000 } from './1731000000000-AdminTables';
import { EmailVerificationAttempts1731100000000 } from './1731100000000-EmailVerificationAttempts';
import { AuthDevices1731200000000 } from './1731200000000-AuthDevices';
import { CommunityInvitations1731300000000 } from './1731300000000-CommunityInvitations';
import { UserProfileBanner1731400000000 } from './1731400000000-UserProfileBanner';
import { ChatMessageImages1731500000000 } from './1731500000000-ChatMessageImages';

/**
 * Migrations are imported explicitly (rather than discovered via a glob) so
 * that a compiled deploy always runs them regardless of the runtime working
 * directory or the glob implementation.
 */
export const MIGRATIONS = [
  InitialSchema1730000000000,
  CommunityMembership1730100000000,
  PollsAndInteractions1730200000000,
  Phase4Through61730300000000,
  UserPreferences1730400000000,
  DmsAndGroupRooms1730500000000,
  ChatReadPointers1730600000000,
  RoomRequests1730700000000,
  DeviceTokens1730800000000,
  Ads1730900000000,
  AdminTables1731000000000,
  EmailVerificationAttempts1731100000000,
  AuthDevices1731200000000,
  CommunityInvitations1731300000000,
  UserProfileBanner1731400000000,
  ChatMessageImages1731500000000,
];
